`timescale 1ns/1ps
`include "game_defs.vh"

module tb_status_encoder;

    reg clk = 0;
    reg reset;

    reg [7:0] position;
    reg [2:0] state;
    reg [5:0] remaining_time;
    reg [5:0] event_time;
    reg [1:0] winner;

    reg tx_busy;
    reg tx_done;

    wire [7:0] tx_data;
    wire tx_start;

    integer errors = 0;
    integer byte_count = 0;
    integer busy_counter = 0;

    reg [7:0] expected [0:11];

    always #10 clk = ~clk;

    status_encoder #(
        .UPDATE_CYCLES(10)
    ) uut (
        .clk(clk),
        .reset(reset),
        .position(position),
        .state(state),
        .remaining_time(remaining_time),
        .event_time(event_time),
        .winner(winner),
        .tx_busy(tx_busy),
        .tx_done(tx_done),
        .tx_data(tx_data),
        .tx_start(tx_start)
    );

    // 模擬 UART TX 的傳送行為
    always @(posedge clk or posedge reset) begin

        if (reset) begin
            tx_busy <= 0;
            tx_done <= 0;
            busy_counter <= 0;
        end
        else begin

            tx_done <= 0;

            // 收到傳送要求
            if (tx_start && !tx_busy) begin

                tx_busy <= 1;
                busy_counter <= 4;

                // 檢查目前傳送的 Byte
                if (byte_count >= 12) begin
                    errors = errors + 1;
                    $display("FAIL: unexpected byte");
                end
                else if (tx_data !== expected[byte_count]) begin
                    errors = errors + 1;
                    $display("FAIL: byte %d RX=%h expected=%h",
                             byte_count, tx_data,
                             expected[byte_count]);
                end
                else
                    $display("PASS: byte %d = %h",
                             byte_count, tx_data);

                byte_count = byte_count + 1;

            end
            else if (tx_busy) begin

                // 模擬傳送需要數個 Clock
                if (busy_counter == 1) begin
                    tx_busy <= 0;
                    tx_done <= 1;
                    busy_counter <= 0;
                end
                else
                    busy_counter <= busy_counter - 1;

            end

            if (tx_start && tx_busy) begin
                errors = errors + 1;
                $display("FAIL: TX started while busy");
            end

        end
    end

    initial begin

        $dumpfile("tb_status_encoder.vcd");
        $dumpvars(0, tb_status_encoder);

        // 第一組封包
        expected[0] = 8'hAA;
        expected[1] = 8'd100;
        expected[2] = `NORMAL;
        expected[3] = 8'd60;
        expected[4] = 8'd0;
        expected[5] = `NO_WINNER;

        // 第二組封包
        expected[6]  = 8'hAA;
        expected[7]  = 8'd150;
        expected[8]  = `FRENZY;
        expected[9]  = 8'd45;
        expected[10] = 8'd5;
        expected[11] = `NO_WINNER;

        reset = 1;
        position = 100;
        state = `NORMAL;
        remaining_time = 60;
        event_time = 0;
        winner = `NO_WINNER;

        #100;
        reset = 0;

        // 第一個封包開始傳送
        wait(byte_count == 1);

        // 傳送途中修改遊戲資訊
        // 第一個封包仍應使用原本的暫存資料
        @(negedge clk);
        position = 150;
        state = `FRENZY;
        remaining_time = 45;
        event_time = 5;

        // 等待兩個封包完成
        wait(byte_count == 12);
        wait(tx_done == 1);

        @(negedge clk);
        reset = 1;

        #1;
        if (tx_start !== 0 || tx_data !== 0) begin
            errors = errors + 1;
            $display("FAIL: reset");
        end

        $display("Total errors: %d", errors);
        $finish;
    end

    initial begin
        #100000;
        $display("FAIL: simulation timeout");
        $finish;
    end

endmodule