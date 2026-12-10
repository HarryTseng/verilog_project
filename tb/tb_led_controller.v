`timescale 1ns/1ps
`include "game_defs.vh"

module tb_led_controller;

    reg [7:0] position;
    reg [2:0] state;
    reg [1:0] winner;

    wire [9:0] led;

    integer errors = 0;

    led_controller uut (
        .position(position),
        .state(state),
        .winner(winner),
        .led(led)
    );

    task check;
        input [9:0] expected;
        begin
            #10;

            if (led !== expected) begin
                errors = errors + 1;
                $display("FAIL: position=%d LED=%b expected=%b",
                         position, led, expected);
            end
            else
                $display("PASS: LED=%b", led);
        end
    endtask

    initial begin

        $dumpfile("tb_led_controller.vcd");
        $dumpvars(0, tb_led_controller);

        // 待機模式
        position = 100;
        state = `IDLE;
        winner = `NO_WINNER;
        check(10'b0000000000);

        // 拔河中心位置
        state = `NORMAL;
        check(10'b0000110000);

        // 紅隊最左側
        position = 0;
        check(10'b1000000000);

        // 第一個區間邊界
        position = 19;
        check(10'b1000000000);

        position = 20;
        check(10'b0100000000);

        // 藍隊方向
        position = 180;
        check(10'b0000000001);

        // 藍隊最右側
        position = 200;
        check(10'b0000000001);

        // 特殊模式仍正常顯示位置
        state = `FRENZY;
        position = 100;
        check(10'b0000110000);

        state = `FREEZE;
        check(10'b0000110000);

        // 紅隊獲勝
        state = `RESULT;
        winner = `RED_WIN;
        check(10'b1111100000);

        // 藍隊獲勝
        winner = `BLUE_WIN;
        check(10'b0000011111);

        // 平手
        winner = `DRAW;
        check(10'b1111111111);

        // 回到待機
        state = `IDLE;
        check(10'b0000000000);

        $display("Total errors: %d", errors);
        $finish;
    end

endmodule