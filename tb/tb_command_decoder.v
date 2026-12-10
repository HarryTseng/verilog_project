`timescale 1ns/1ps
`include "game_defs.vh"

module tb_command_decoder;

    reg clk = 0;
    reg reset;
    reg [7:0] rx_data;
    reg rx_valid;

    wire start;
    wire restart;
    wire red_click;
    wire blue_click;

    integer errors = 0;

    always #10 clk = ~clk;

    command_decoder uut (
        .clk(clk),
        .reset(reset),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .start(start),
        .restart(restart),
        .red_click(red_click),
        .blue_click(blue_click)
    );

    // 檢查四個輸出訊號
    task check;
        input [3:0] expected;
        begin
            #1;

            if ({start, restart, red_click, blue_click}
                !== expected) begin
                errors = errors + 1;
                $display("FAIL: command=%h", rx_data);
            end
            else
                $display("PASS: command=%h", rx_data);
        end
    endtask

    // 模擬收到一個 UART Byte
    task send_command;
        input [7:0] command;
        input [3:0] expected;
        begin
            @(negedge clk);
            rx_data = command;
            rx_valid = 1;

            @(posedge clk);
            check(expected);

            // 下一個 Clock 必須清除輸出
            @(negedge clk);
            rx_valid = 0;

            @(posedge clk);
            check(4'b0000);
        end
    endtask

    initial begin

        $dumpfile("tb_command_decoder.vcd");
        $dumpvars(0, tb_command_decoder);

        reset = 1;
        rx_data = 0;
        rx_valid = 0;

        @(posedge clk);
        check(4'b0000);

        @(negedge clk);
        reset = 0;

        // 四種有效指令
        send_command(`CMD_START,   4'b1000);
        send_command(`CMD_RESTART, 4'b0100);
        send_command(`CMD_RED,     4'b0010);
        send_command(`CMD_BLUE,    4'b0001);

        // 無效指令
        send_command(8'hFF, 4'b0000);

        // rx_valid 為 0，不應執行指令
        @(negedge clk);
        rx_data = `CMD_RED;
        rx_valid = 0;

        @(posedge clk);
        check(4'b0000);

        // 指令執行期間 Reset
        @(negedge clk);
        rx_data = `CMD_START;
        rx_valid = 1;

        @(posedge clk);
        check(4'b1000);

        @(negedge clk);
        reset = 1;
        rx_valid = 0;
        check(4'b0000);

        $display("Total errors: %d", errors);
        $finish;
    end

endmodule