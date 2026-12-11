"""Serial communication with the LinkIt bridge."""

from __future__ import annotations

import threading
from dataclasses import dataclass
from typing import Callable


COMMANDS = {
    "start": 0x01,
    "red": 0x02,
    "blue": 0x03,
    "restart": 0x04,
}

STATUS_FRAME_MARKER = 0xAA
STATUS_FRAME_SIZE = 6


class CommunicationError(Exception):
    pass


@dataclass(frozen=True)
class FPGAStatus:
    position: int
    state: int
    remaining_time: int
    event_time: int
    winner: int


def parse_status_frame(frame: bytes) -> FPGAStatus:
    if len(frame) != STATUS_FRAME_SIZE:
        raise CommunicationError(
            f"Status frame must be {STATUS_FRAME_SIZE} bytes"
        )
    if frame[0] != STATUS_FRAME_MARKER:
        raise CommunicationError("Status frame has an invalid start marker")

    values = {
        "position": frame[1],
        "state": frame[2],
        "remaining_time": frame[3],
        "event_time": frame[4],
        "winner": frame[5],
    }
    limits = {
        "position": (0, 200),
        "state": (0, 4),
        "remaining_time": (0, 60),
        "event_time": (0, 60),
        "winner": (0, 3),
    }
    for key, (minimum, maximum) in limits.items():
        value = values[key]
        if not minimum <= value <= maximum:
            raise CommunicationError(f"Status field {key!r} is out of range")
    return FPGAStatus(**values)


class StatusFrameDecoder:
    def __init__(self) -> None:
        self._buffer = bytearray()

    def feed(self, data: bytes) -> tuple[list[FPGAStatus], list[str]]:
        statuses = []
        errors = []

        for value in data:
            if not self._buffer:
                if value == STATUS_FRAME_MARKER:
                    self._buffer.append(value)
                continue

            self._buffer.append(value)
            if len(self._buffer) < STATUS_FRAME_SIZE:
                continue

            try:
                statuses.append(parse_status_frame(bytes(self._buffer)))
                self._buffer.clear()
            except CommunicationError as error:
                errors.append(str(error))
                self._resync()

        return statuses, errors

    def _resync(self) -> None:
        marker_index = self._buffer.find(bytes((STATUS_FRAME_MARKER,)), 1)
        if marker_index == -1:
            self._buffer.clear()
        else:
            del self._buffer[:marker_index]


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
        decoder = StatusFrameDecoder()
        while not self._stop.is_set():
            try:
                raw = self._serial.read(1)
            except OSError as error:
                if not self._stop.is_set():
                    self.on_error(f"Serial read failed: {error}")
                return
            if not raw:
                continue

            statuses, errors = decoder.feed(raw)
            for error in errors:
                self.on_error(error)
            for status in statuses:
                self.on_status(status)

    def close(self) -> None:
        self._stop.set()
        if self._serial is not None and self._serial.is_open:
            self._serial.close()
        if self._reader is not None:
            self._reader.join(timeout=1)
