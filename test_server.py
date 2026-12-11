import unittest

from communication import (
    CommunicationError,
    StatusFrameDecoder,
    parse_status_frame,
)
from server import ApiError, GameService


class WebGameTests(unittest.TestCase):
    def setUp(self):
        self.service = GameService(start_worker=False)

    def tearDown(self):
        self.service.close()

    def join(self, nickname):
        return self.service.join(nickname)

    def test_auto_assignment_keeps_teams_balanced(self):
        teams = [self.join(name)["team"] for name in ("甲", "乙", "丙", "丁")]
        self.assertEqual(teams, ["red", "blue", "red", "blue"])
        snapshot = self.service.snapshot()
        self.assertEqual(snapshot["teams"]["red"]["players"][0]["team"], "red")

    def test_join_rejects_empty_or_overlong_names(self):
        with self.assertRaises(ApiError):
            self.join("   ")
        with self.assertRaises(ApiError):
            self.join("名" * 21)

    def test_simultaneous_team_clicks_cancel_out(self):
        red = self.join("紅隊玩家")
        blue = self.join("藍隊玩家")
        self.service.start_game()
        self.service.click(red["player_id"])
        self.service.click(blue["player_id"])
        self.service.flush_pending_clicks()
        self.assertEqual(self.service.snapshot()["game"]["position"], 100)

    def test_red_click_moves_rope_toward_red_goal(self):
        red = self.join("紅隊玩家")
        self.service.start_game()
        self.service.click(red["player_id"])
        self.service.flush_pending_clicks()
        self.assertEqual(self.service.snapshot()["game"]["position"], 99)

    def test_freeze_click_is_counted_as_a_violation_and_reverses_position(self):
        red = self.join("紅隊玩家")
        self.service.start_game()
        with self.service._lock:
            self.service._state["state"] = 3
            self.service._state["event_time"] = 4
        self.service.click(red["player_id"])
        self.service.flush_pending_clicks()
        snapshot = self.service.snapshot()
        self.assertEqual(snapshot["game"]["position"], 101)
        self.assertEqual(snapshot["teams"]["red"]["violations"], 1)

    def test_winning_team_mvp_is_reported(self):
        red = self.join("紅隊玩家")
        self.service.start_game()
        for _ in range(100):
            self.service.click(red["player_id"])
        self.service.flush_pending_clicks()
        snapshot = self.service.snapshot()
        self.assertEqual(snapshot["game"]["winner"], 1)
        self.assertEqual(snapshot["game"]["mvp"]["nickname"], "紅隊玩家")

    def test_binary_status_frame_validation(self):
        status = parse_status_frame(bytes((0xAA, 100, 1, 60, 0, 0)))
        self.assertEqual(status.position, 100)
        with self.assertRaises(CommunicationError):
            parse_status_frame(bytes((0xAA, 201, 1, 60, 0, 0)))

    def test_status_decoder_handles_noise_split_frames_and_marker_in_payload(self):
        decoder = StatusFrameDecoder()
        first_frame = bytes((0xAA, 100, 1, 60, 0, 0))
        second_frame = bytes((0xAA, 0xAA, 2, 45, 5, 1))

        self.assertEqual(decoder.feed(b"\x00" + first_frame[:3]), ([], []))
        statuses, errors = decoder.feed(first_frame[3:] + second_frame)

        self.assertEqual(errors, [])
        self.assertEqual([status.position for status in statuses], [100, 170])
        self.assertEqual(statuses[1].state, 2)

    def test_status_decoder_recovers_after_invalid_frame(self):
        decoder = StatusFrameDecoder()
        invalid_frame = bytes((0xAA, 255, 1, 60, 0, 0))
        valid_frame = bytes((0xAA, 100, 1, 60, 0, 0))

        statuses, errors = decoder.feed(invalid_frame + valid_frame)

        self.assertEqual(len(errors), 1)
        self.assertEqual([status.position for status in statuses], [100])


if __name__ == "__main__":
    unittest.main()
