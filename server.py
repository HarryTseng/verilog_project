from __future__ import annotations

import argparse
import json
import random
import secrets
import socket
import threading
import time
import unicodedata
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

from communication import CommunicationError, FPGAStatus, SerialLink


ROOT = Path(__file__).resolve().parent
FRONT_END = ROOT / "front_end"
STATE_NAMES = {
    0: "IDLE",
    1: "NORMAL",
    2: "FRENZY",
    3: "FREEZE",
    4: "RESULT",
}
STATE_LABELS = {
    0: "等待開始",
    1: "正常拔河",
    2: "雙倍力量",
    3: "紅燈懲罰",
    4: "遊戲結束",
}
WINNER_NAMES = {0: "none", 1: "red", 2: "blue", 3: "draw"}
WINNER_LABELS = {0: "尚未決定", 1: "紅隊獲勝", 2: "藍隊獲勝", 3: "平手"}
ACTIVE_STATES = {1, 2, 3}
TEAM_NAMES = {"red": "紅隊", "blue": "藍隊"}
TEAM_COMMANDS = {"red": "red", "blue": "blue"}


class ApiError(Exception):
    def __init__(self, message: str, status: int = 400) -> None:
        super().__init__(message)
        self.status = status


class GameService:
    def __init__(
        self,
        bridge: SerialLink | None = None,
        *,
        start_worker: bool = True,
    ) -> None:
        self.bridge = bridge
        self.simulation = bridge is None
        self._lock = threading.RLock()
        self._changed = threading.Condition(self._lock)
        self._wake_worker = threading.Event()
        self._stop_worker = threading.Event()
        self._worker: threading.Thread | None = None
        self._random = random.Random()
        self._next_tie_team = "red"
        self._next_tick = 0.0
        self._revision = 0
        self._players: dict[str, dict] = {}
        self._join_order = 0
        self._pending_clicks = {"red": 0, "blue": 0}
        self._last_result = False
        self._state = {
            "position": 100,
            "state": 0,
            "remaining_time": 0,
            "event_time": 0,
            "winner": 0,
            "cooldown": 0,
            "error": None,
        }
        if start_worker:
            self._worker = threading.Thread(target=self._run, daemon=True)
            self._worker.start()

    def _publish_locked(self) -> None:
        self._revision += 1
        self._changed.notify_all()

    def join(self, nickname: object) -> dict:
        if not isinstance(nickname, str):
            raise ApiError("請輸入暱稱。")
        name = unicodedata.normalize("NFKC", nickname).strip()
        if not name or len(name) > 20 or any(unicodedata.category(c) == "Cc" for c in name):
            raise ApiError("暱稱需為 1 到 20 個字，且不能包含控制字元。")

        with self._changed:
            if self._state["state"] != 0:
                raise ApiError("遊戲開始後暫不接受新玩家。", 409)
            counts = {team: self._team_count_locked(team) for team in ("red", "blue")}
            if counts["red"] < counts["blue"]:
                team = "red"
            elif counts["blue"] < counts["red"]:
                team = "blue"
            else:
                team = self._next_tie_team
            self._next_tie_team = "blue" if team == "red" else "red"

            player_id = secrets.token_urlsafe(18)
            self._join_order += 1
            self._players[player_id] = {
                "id": player_id,
                "nickname": name,
                "team": team,
                "clicks": 0,
                "violations": 0,
                "order": self._join_order,
            }
            self._publish_locked()
            return {"player_id": player_id, "nickname": name, "team": team}

    def start_game(self) -> None:
        with self._changed:
            if self._state["state"] != 0:
                raise ApiError("目前不是等待開始狀態。", 409)
            self._send_command_locked("start")
            self._players = {
                player_id: {**player, "clicks": 0, "violations": 0}
                for player_id, player in self._players.items()
            }
            self._state.update(
                state=1,
                position=100,
                remaining_time=60,
                event_time=0,
                winner=0,
                cooldown=0,
                error=None,
            )
            self._last_result = False
            self._next_tick = time.monotonic() + 1
            self._publish_locked()

    def restart_game(self) -> None:
        with self._changed:
            if self._state["state"] != 4:
                raise ApiError("只有遊戲結束後才能重新開始。", 409)
            self._send_command_locked("restart")
            self._state["state"] = 0
            self._state["event_time"] = 0
            self._publish_locked()

    def click(self, player_id: object) -> None:
        if not isinstance(player_id, str):
            raise ApiError("玩家資料無效。")
        with self._changed:
            player = self._players.get(player_id)
            if player is None:
                raise ApiError("找不到玩家，請重新加入遊戲。", 404)
            if self._state["state"] not in ACTIVE_STATES:
                raise ApiError("目前不是遊戲進行狀態。", 409)
            player["clicks"] += 1
            if self._state["state"] == 3:
                player["violations"] += 1
            self._pending_clicks[player["team"]] += 1
            self._publish_locked()
            self._wake_worker.set()

    def update_fpga(self, status: FPGAStatus) -> None:
        with self._changed:
            old_state = self._state["state"]
            self._state.update(
                position=status.position,
                state=status.state,
                remaining_time=status.remaining_time,
                event_time=status.event_time,
                winner=status.winner,
                error=None,
            )
            if status.state == 4:
                self._last_result = True
            elif old_state == 4 and status.state == 0:
                self._state["event_time"] = 0
            self._publish_locked()

    def set_error(self, message: str) -> None:
        with self._changed:
            self._state["error"] = message
            self._publish_locked()

    def snapshot(self) -> dict:
        with self._lock:
            return self._snapshot_locked()

    def wait_for_update(self, revision: int, timeout: float) -> tuple[int, dict]:
        with self._changed:
            if self._revision <= revision:
                self._changed.wait(timeout)
            return self._revision, self._snapshot_locked()

    def _snapshot_locked(self) -> dict:
        players = sorted(self._players.values(), key=lambda player: player["order"])
        teams = {}
        for team in ("red", "blue"):
            members = [player for player in players if player["team"] == team]
            teams[team] = {
                "name": TEAM_NAMES[team],
                "count": len(members),
                "clicks": sum(player["clicks"] for player in members),
                "violations": sum(player["violations"] for player in members),
                "players": [
                    {
                        "id": player["id"],
                        "nickname": player["nickname"],
                        "team": player["team"],
                        "clicks": player["clicks"],
                        "violations": player["violations"],
                    }
                    for player in members
                ],
            }

        mvp = None
        if self._last_result:
            winner = self._state["winner"]
            eligible = [
                player
                for player in players
                if winner == 3 or winner == 0 or player["team"] == WINNER_NAMES[winner]
            ]
            if eligible:
                best = max(eligible, key=lambda player: (player["clicks"], -player["order"]))
                mvp = {
                    "nickname": best["nickname"],
                    "team": best["team"],
                    "clicks": best["clicks"],
                }

        state = self._state
        return {
            "revision": self._revision,
            "game": {
                "position": state["position"],
                "state": state["state"],
                "state_name": STATE_NAMES[state["state"]],
                "state_label": STATE_LABELS[state["state"]],
                "remaining_time": state["remaining_time"],
                "event_time": state["event_time"],
                "winner": state["winner"],
                "winner_name": WINNER_NAMES[state["winner"]],
                "winner_label": WINNER_LABELS[state["winner"]],
                "error": state["error"],
                "simulation": self.simulation,
                "mvp": mvp,
            },
            "teams": teams,
        }

    def _team_count_locked(self, team: str) -> int:
        return sum(player["team"] == team for player in self._players.values())

    def _send_command_locked(self, command: str) -> None:
        if self.bridge is not None:
            try:
                self.bridge.send_command(command)
            except CommunicationError as error:
                self._state["error"] = str(error)
                self._publish_locked()
                raise ApiError(str(error), 503) from error

    def _run(self) -> None:
        while not self._stop_worker.is_set():
            self._wake_worker.wait(0.05)
            self._wake_worker.clear()

            with self._changed:
                changed = False
                pending = self._pending_clicks
                self._pending_clicks = {"red": 0, "blue": 0}
                active = self._state["state"] in ACTIVE_STATES
                if self.simulation and active:
                    changed = self._apply_simulated_clicks_locked(pending)
                elif not active:
                    pending = {"red": 0, "blue": 0}

                if self.simulation and self._state["state"] in ACTIVE_STATES:
                    now = time.monotonic()
                    if self._next_tick and now >= self._next_tick:
                        while now >= self._next_tick and self._state["state"] in ACTIVE_STATES:
                            self._advance_simulation_second_locked()
                            self._next_tick += 1
                            changed = True

                if changed:
                    self._publish_locked()

            if self.bridge is not None and (pending["red"] or pending["blue"]):
                if pending["red"] > pending["blue"]:
                    command, count = "red", pending["red"] - pending["blue"]
                else:
                    command, count = "blue", pending["blue"] - pending["red"]
                for _ in range(count):
                    try:
                        self.bridge.send_command(command)
                    except CommunicationError as error:
                        self.set_error(str(error))
                        break

    def _apply_simulated_clicks_locked(self, clicks: dict[str, int]) -> bool:
        if self._state["state"] not in ACTIVE_STATES:
            return False
        difference = clicks["blue"] - clicks["red"]
        if difference == 0:
            return False
        force = {1: 1, 2: 2, 3: -1}[self._state["state"]]
        position = self._state["position"] + difference * force
        if position <= 0:
            self._state["position"] = 0
            self._finish_locked(1)
        elif position >= 200:
            self._state["position"] = 200
            self._finish_locked(2)
        else:
            self._state["position"] = position
        return True

    def _advance_simulation_second_locked(self) -> None:
        if self._state["remaining_time"] > 0:
            self._state["remaining_time"] -= 1
        if self._state["remaining_time"] == 0:
            position = self._state["position"]
            self._finish_locked(1 if position < 100 else 2 if position > 100 else 3)
            return

        if self._state["state"] in (2, 3):
            self._state["event_time"] -= 1
            if self._state["event_time"] <= 0:
                self._state["state"] = 1
                self._state["event_time"] = 0

        if self._state["cooldown"] > 0:
            self._state["cooldown"] -= 1
        elif self._state["state"] == 1 and self._random.randrange(16) == 0:
            self._state["state"] = self._random.choice((2, 3))
            self._state["event_time"] = 5 if self._state["state"] == 2 else 4
            self._state["cooldown"] = 8

    def _finish_locked(self, winner: int) -> None:
        self._state.update(state=4, event_time=0, winner=winner)
        self._last_result = True

    def flush_pending_clicks(self) -> None:
        with self._changed:
            pending = self._pending_clicks
            self._pending_clicks = {"red": 0, "blue": 0}
            if self.simulation and self._state["state"] in ACTIVE_STATES:
                if self._apply_simulated_clicks_locked(pending):
                    self._publish_locked()

    def close(self) -> None:
        self._stop_worker.set()
        self._wake_worker.set()
        if self._worker is not None:
            self._worker.join(timeout=1)
        if self.bridge is not None:
            self.bridge.close()


class GameRequestHandler(BaseHTTPRequestHandler):
    service: GameService
    join_url: str

    def do_GET(self) -> None:
        path = urlsplit(self.path).path
        pages = {
            "/": ("player.html", "text/html; charset=utf-8"),
            "/player": ("player.html", "text/html; charset=utf-8"),
            "/display": ("display.html", "text/html; charset=utf-8"),
            "/game.js": ("game.js", "text/javascript; charset=utf-8"),
            "/style.css": ("style.css", "text/css; charset=utf-8"),
        }
        if path in pages:
            filename, content_type = pages[path]
            self._send_file(FRONT_END / filename, content_type)
        elif path == "/api/state":
            self._send_json(self.service.snapshot())
        elif path == "/api/config":
            self._send_json(
                {
                    "join_url": self.join_url,
                    "simulation": self.service.simulation,
                }
            )
        elif path == "/api/events":
            self._send_events()
        elif path == "/api/qrcode.svg":
            self._send_qr()
        else:
            self._send_json({"error": "找不到這個頁面。"}, 404)

    def do_POST(self) -> None:
        try:
            payload = self._read_json()
            path = urlsplit(self.path).path
            if path == "/api/join":
                result = self.service.join(payload.get("nickname"))
            elif path == "/api/click":
                self.service.click(payload.get("player_id"))
                result = {"ok": True}
            elif path == "/api/start":
                self.service.start_game()
                result = {"ok": True}
            elif path == "/api/restart":
                self.service.restart_game()
                result = {"ok": True}
            else:
                self._send_json({"error": "找不到這個 API。"}, 404)
                return
            self._send_json(result)
        except ApiError as error:
            self._send_json({"error": str(error)}, error.status)
        except (json.JSONDecodeError, UnicodeDecodeError, ValueError) as error:
            self._send_json({"error": f"請求資料格式錯誤：{error}"}, 400)

    def _read_json(self) -> dict:
        if self.headers.get_content_type() != "application/json":
            raise ApiError("API 請求必須使用 JSON。", 415)
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError as error:
            raise ApiError("請求長度無效。") from error
        if length <= 0 or length > 4096:
            raise ApiError("請求內容為空或超過大小限制。", 413)
        payload = json.loads(self.rfile.read(length).decode("utf-8"))
        if not isinstance(payload, dict):
            raise ApiError("JSON 最外層必須是物件。")
        return payload

    def _send_file(self, path: Path, content_type: str) -> None:
        try:
            body = path.read_bytes()
        except OSError:
            self._send_json({"error": "網頁檔案無法讀取。"}, 500)
            return
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, payload: dict, status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_events(self) -> None:
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "keep-alive")
        self.send_header("X-Accel-Buffering", "no")
        self.end_headers()
        revision = -1
        try:
            while True:
                new_revision, snapshot = self.service.wait_for_update(revision, 15)
                if new_revision == revision:
                    self.wfile.write(b": keep-alive\n\n")
                else:
                    data = json.dumps(snapshot, ensure_ascii=False)
                    self.wfile.write(f"data: {data}\n\n".encode("utf-8"))
                    revision = new_revision
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError, OSError):
            return

    def _send_qr(self) -> None:
        try:
            import qrcode
            import qrcode.image.svg
        except ImportError:
            self._send_json(
                {"error": "尚未安裝 QR Code 套件，請執行 pip install -r requirements.txt。"},
                503,
            )
            return

        image = qrcode.make(
            self.join_url,
            image_factory=qrcode.image.svg.SvgPathImage,
            box_size=6,
            border=3,
        )
        from io import BytesIO

        output = BytesIO()
        image.save(output)
        body = output.getvalue()
        self.send_response(200)
        self.send_header("Content-Type", "image/svg+xml")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, format_string: str, *args) -> None:
        print(f"[web] {self.address_string()} - {format_string % args}")


def detect_lan_ip() -> str:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("192.0.2.1", 80))
        return sock.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        sock.close()


def main() -> None:
    parser = argparse.ArgumentParser(description="多人數位拔河網頁伺服器")
    parser.add_argument("--host", default="0.0.0.0", help="監聽位址，預設接受區域網路連線")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--serial-port", help="LinkIt USB serial port; omitted means simulation mode")
    parser.add_argument("--public-url", help="玩家可連線的基底網址，用於 QR Code")
    args = parser.parse_args()

    service = GameService(start_worker=False)
    if args.serial_port:
        bridge = SerialLink(args.serial_port, service.update_fpga, service.set_error)
        bridge.start()
        service.bridge = bridge
        service.simulation = False
    service._worker = threading.Thread(target=service._run, daemon=True)
    service._worker.start()

    base_url = (args.public_url or f"http://{detect_lan_ip()}:{args.port}").rstrip("/")
    handler = type(
        "ConfiguredGameRequestHandler",
        (GameRequestHandler,),
        {"service": service, "join_url": f"{base_url}/"},
    )
    server = ThreadingHTTPServer((args.host, args.port), handler)
    server.daemon_threads = True
    print(f"手機加入：{base_url}/")
    print(f"投影畫面：{base_url}/display")
    print("模式：硬體連線" if not service.simulation else "模式：模擬（未連接 FPGA）")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n關閉伺服器...")
    finally:
        server.server_close()
        service.close()


if __name__ == "__main__":
    main()
