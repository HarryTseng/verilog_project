`timescale 1ns/1ps

module tb_uart_tx;

    reg clk = 0;
    reg reset;
    reg tx_start;
    reg [7:0] tx_data;

    wire tx;
    wire tx_busy;
    wire tx_done;

    localparam CLK_FREQ = 50_000_000;
    localparam BAUD_RATE = 5_000_000;
    localparam BIT_TIME = 200;

    integer errors = 0;
    integer done_count = 0;

    always #10 clk = ~clk;

    uart_tx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) uut (
        .clk(clk),
        .reset(reset),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(tx),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    // 記錄傳送完成的次數
    always @(posedge clk) begin
        #1;
        if (!reset && tx_done)
            done_count = done_count + 1;
    end

    task check_bit;
        input expected;
        begin
            if (tx !== expected) begin
                errors = errors + 1;
                $display("FAIL: TX=%b expected=%b",
                         tx, expected);
            end
        end
    endtask

    // 傳送資料並檢查 UART 波形
    task test_byte;
        input [7:0] data;
        integer i;
        integer old_done_count;
        begin
            old_done_count = done_count;

            @(negedge clk);
            tx_data = data;
            tx_start = 1;

            // 等待 Start Bit
            @(negedge tx);

            // 在 Bit 中間取樣
            #(BIT_TIME / 2);
            check_bit(1'b0);

            if (tx_busy !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL: tx_busy");
            end

            // 檢查八個 Data Bits
            for (i = 0; i < 8; i = i + 1) begin
                #(BIT_TIME);
                check_bit(data[i]);
            end

            // 檢查 Stop Bit
            #(BIT_TIME);
            check_bit(1'b1);

            // 等待傳送完成
            wait(tx_done == 1'b1);
            @(negedge clk);

            if (tx_busy !== 1'b0 ||
                done_count != old_done_count + 1) begin
                errors = errors + 1;
                $display("FAIL: TX completion");
            end
            else
                $display("TX completed: %h", data);

            @(posedge clk);
            #1;

            if (tx_done !== 0) begin
                errors = errors + 1;
                $display("FAIL: tx_done pulse too long");
            end
        end
    endtask

    // 確保 tx_start 只維持一個 Clock
    always @(posedge clk) begin
        if (tx_start)
            tx_start <= 0;
    end

    initial begin

        $dumpfile("tb_uart_tx.vcd");
        $dumpvars(0, tb_uart_tx);

        reset = 1;
        tx_start = 0;
        tx_data = 0;

        #100;

        if (tx !== 1 || tx_busy !== 0 ||
            tx_done !== 0) begin
            errors = errors + 1;
            $display("FAIL: reset");
        end

        reset = 0;

        // 一般資料
        test_byte(8'h55);
        test_byte(8'hA3);

        // 邊界資料
        test_byte(8'h00);
        test_byte(8'hFF);

        $display("Total errors: %d", errors);
        $finish;
    end

    // 避免模擬無限等待
    initial begin
        #100000;
        $display("FAIL: simulation timeout");
        $finish;
    end

endmodule