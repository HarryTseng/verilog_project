`timescale 1ns/1ps

module tb_uart_rx;

    reg clk = 0;
    reg reset;
    reg rx;

    wire [7:0] rx_data;
    wire rx_valid;

    // 50 MHz Clock
    localparam CLK_FREQ = 50_000_000;

    // 為了縮短模擬時間，提高測試 Baud Rate
    localparam BAUD_RATE = 5_000_000;
    localparam BIT_TIME = 200;

    integer errors = 0;
    integer received_count = 0;

    reg [7:0] expected_data [0:3];
    reg previous_valid = 0;

    always #10 clk = ~clk;

    uart_rx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) uut (
        .clk(clk),
        .reset(reset),
        .rx(rx),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    // 模擬 UART 傳送一個 Byte
    task send_byte;
        input [7:0] data;
        input stop_bit;
        integer i;
        begin
            // Start Bit
            rx = 0;
            #(BIT_TIME);

            // 8 個 Data Bits，LSB First
            for (i = 0; i < 8; i = i + 1) begin
                rx = data[i];
                #(BIT_TIME);
            end

            // Stop Bit
            rx = stop_bit;
            #(BIT_TIME);

            rx = 1;
        end
    endtask

    // 自動檢查接收到的資料
    always @(posedge clk) begin
        #1;

        if (!reset) begin

            // rx_valid 不可連續維持兩個 Clock
            if (rx_valid && previous_valid) begin
                errors = errors + 1;
                $display("FAIL: rx_valid pulse too long");
            end

            if (rx_valid) begin

                if (received_count >= 4) begin
                    errors = errors + 1;
                    $display("FAIL: unexpected byte");
                end
                else if (rx_data !==
                         expected_data[received_count]) begin
                    errors = errors + 1;
                    $display("FAIL: RX=%h expected=%h",
                             rx_data,
                             expected_data[received_count]);
                end
                else
                    $display("PASS: RX=%h", rx_data);

                received_count = received_count + 1;
            end

        end

        previous_valid = rx_valid;
    end

    initial begin

        $dumpfile("tb_uart_rx.vcd");
        $dumpvars(0, tb_uart_rx);

        expected_data[0] = 8'h55;
        expected_data[1] = 8'hA3;
        expected_data[2] = 8'h00;
        expected_data[3] = 8'hFF;

        reset = 1;
        rx = 1;

        #100;
        reset = 0;

        // 一般資料
        #100;
        send_byte(8'h55, 1'b1);

        // 連續接收
        send_byte(8'hA3, 1'b1);
        send_byte(8'h00, 1'b1);
        send_byte(8'hFF, 1'b1);

        #(BIT_TIME * 2);

        // 錯誤 Stop Bit，不應產生 rx_valid
        send_byte(8'hA5, 1'b0);

        #(BIT_TIME * 15);

        if (received_count != 4) begin
            errors = errors + 1;
            $display("FAIL: received count=%d",
                     received_count);
        end

        // Reset 檢查
        reset = 1;
        #1;

        if (rx_valid !== 0 || rx_data !== 0) begin
            errors = errors + 1;
            $display("FAIL: reset");
        end

        $display("Total errors: %d", errors);
        $finish;
    end

endmodule