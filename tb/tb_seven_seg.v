// 測試七段顯示器在不同遊戲狀態、剩餘時間及勝負結果下的輸出。
// 自動比對實際輸出與預期輸出，並統計測試結果。

`timescale 1ns/1ps
`include "game_defs.vh"

module tb_seven_seg;

    reg [5:0] remaining_time;
    reg [5:0] event_time;
    reg [2:0] state;
    reg [1:0] winner;

    wire [7:0] HEX0;
    wire [7:0] HEX1;
    wire [7:0] HEX2;
    wire [7:0] HEX3;
    wire [7:0] HEX4;
    wire [7:0] HEX5;

    integer pass_count;
    integer fail_count;

    // 建立待測試的 Module
    seven_seg dut (
        .remaining_time(remaining_time),
        .event_time(event_time),
        .state(state),
        .winner(winner),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),
        .HEX4(HEX4),
        .HEX5(HEX5)
    );

    // 比對六個七段顯示器的實際輸出與預期輸出
    task check_result;
        input [255:0] test_name;
        input [47:0] expected;

        reg [47:0] actual;

        begin
            #10;

            actual = {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0};

            if (actual === expected) begin
                pass_count = pass_count + 1;
                $display("[PASS] %0s", test_name);
            end
            else begin
                fail_count = fail_count + 1;
                $display("[FAIL] %0s", test_name);
                $display("Expected: %h", expected);
                $display("Actual:   %h", actual);
            end
        end
    endtask

    initial begin

        pass_count = 0;
        fail_count = 0;

        // Test 1：等待開始，所有顯示器熄滅
        state = `IDLE;
        remaining_time = 60;
        event_time = 0;
        winner = `NO_WINNER;

        check_result("IDLE", 48'hFFFFFFFFFFFF);

        // Test 2：正常模式，剩餘 47 秒
        state = `NORMAL;
        remaining_time = 47;
        event_time = 0;
        winner = `NO_WINNER;

        check_result("NORMAL", 48'hFFFFABFF99F8);

        // Test 3：雙倍模式，事件剩餘 5 秒
        state = `FRENZY;
        remaining_time = 35;
        event_time = 5;
        winner = `NO_WINNER;

        check_result("FRENZY", 48'hFFFF8E92B092);

        // Test 4：禁止點擊模式，事件剩餘 4 秒
        state = `FREEZE;
        remaining_time = 20;
        event_time = 4;
        winner = `NO_WINNER;

        check_result("FREEZE", 48'hFFFF8C99A4C0);

        // Test 5：紅隊獲勝
        state = `RESULT;
        remaining_time = 12;
        event_time = 0;
        winner = `RED_WIN;

        check_result("RED WIN", 48'hAFFFFFFFF9A4);

        // Test 6：藍隊獲勝，剩餘時間小於 10 秒
        state = `RESULT;
        remaining_time = 8;
        event_time = 0;
        winner = `BLUE_WIN;

        check_result("BLUE WIN", 48'h83FFFFFFC080);

        // Test 7：平手，剩餘時間為 0
        state = `RESULT;
        remaining_time = 0;
        event_time = 0;
        winner = `DRAW;

        check_result("DRAW", 48'hA1FFFFFFC0C0);

        // Test 8：重新開始，確認上一場結果不會殘留
        state = `IDLE;
        remaining_time = 60;
        event_time = 0;
        winner = `RED_WIN;

        check_result("RESTART", 48'hFFFFFFFFFFFF);

        // Test 9：遊戲時間上限
        state = `NORMAL;
        remaining_time = 60;
        event_time = 0;
        winner = `NO_WINNER;

        check_result("MAX TIME", 48'hFFFFABFF82C0);

        // Test 10：特殊事件倒數至 0
        state = `FRENZY;
        remaining_time = 10;
        event_time = 0;
        winner = `NO_WINNER;

        check_result("EVENT TIME ZERO", 48'hFFFF8EC0F9C0);

        // 顯示測試結果
        $display("Total:  %0d", pass_count + fail_count);
        $display("Passed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        $finish;
    end

endmodule