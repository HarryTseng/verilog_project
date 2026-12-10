"""Serial communication with the LinkIt bridge.

Commands are the one-byte values defined in game_defs.vh. The bridge sends
newline-delimited JSON status records:
{"type":"status","position":100,"state":1,"remaining_time":60,
 "event_time":0,"winner":0}
"""

from __future__ import annotations

import json
import threading
from dataclasses import dataclass
from typing import Callable


COMMANDS = {
    "start": 0x01,
    "red": 0x02,
    "blue": 0x03,
    "restart": 0x04,
}


class CommunicationError(Exception):
    pass


@dataclass(frozen=True)
class FPGAStatus:
    position: int
    state: int
    remaining_time: int
    event_time: int
    winner: int


def parse_status_line(raw: bytes | str) -> FPGAStatus:
    try:
        line = raw.decode("utf-8") if isinstance(raw, bytes) else raw
        message = json.loads(line)
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise CommunicationError("Received invalid JSON status from bridge") from error

    if not isinstance(message, dict) or message.get("type") != "status":
        raise CommunicationError("Expected a status record from bridge")

    values = {}
    limits = {
        "position": (0, 200),
        "state": (0, 4),
        "remaining_time": (0, 60),
        "event_time": (0, 60),
        "winner": (0, 3),
    }
    for key, (minimum, maximum) in limits.items():
        value = message.get(key)
        if isinstance(value, bool) or not isinstance(value, int):
            raise CommunicationError(f"Status field {key!r} must be an integer")
        if not minimum <= value <= maximum:
            raise CommunicationError(f"Status field {key!r} is out of range")
        values[key] = value
    return FPGAStatus(**values)


class SerialLink:
    def __init__(
        self,
        port: str,
        on_status: Callable[[FPGAStatus], None],
        on_error: Callable[[str], None],
        baudrate: int = 115200,
    ) -> None:
        self.port = port
        self.baudrate = baudrate
        self.on_status = on_status
        self.on_error = on_error
        self._serial = None
        self._write_lock = threading.Lock()
        self._stop = threading.Event()
        self._reader: threading.Thread | None = None

    def start(self) -> None:
        try:
            import serial
        except ImportError as error:
            raise CommunicationError(
                "Install dependencies with: python -m pip install -r requirements.txt"
            ) from error

        try:
            self._serial = serial.Serial(self.port, self.baudrate, timeout=0.25)
        except (serial.SerialException, OSError) as error:
            raise CommunicationError(f"Cannot open serial port {self.port}: {error}") from error

        self._reader = threading.Thread(target=self._read_status, daemon=True)
        self._reader.start()

    def send_command(self, command: str) -> None:
        if command not in COMMANDS:
            raise CommunicationError(f"Unknown command: {command}")
        if self._serial is None or not self._serial.is_open:
            raise CommunicationError("Serial bridge is not connected")
        try:
            with self._write_lock:
                self._serial.write(bytes((COMMANDS[command],)))
                self._serial.flush()
        except OSError as error:
            raise CommunicationError(f"Failed to send {command} command: {error}") from error

    def _read_status(self) -> None:
        while not self._stop.is_set():
            try:
                raw = self._serial.readline()
            except OSError as error:
                if not self._stop.is_set():
                    self.on_error(f"Serial read failed: {error}")
                return
            if not raw:
                continue
            try:
                status = parse_status_line(raw)
            except CommunicationError as error:
                self.on_error(str(error))
                continue
            self.on_status(status)

    def close(self) -> None:
        self._stop.set()
        if self._serial is not None and self._serial.is_open:
            self._serial.close()
        if self._reader is not None:
            self._reader.join(timeout=1)
