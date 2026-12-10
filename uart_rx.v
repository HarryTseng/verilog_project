// 接收外部設備透過 UART 傳送的資料，
// 將序列訊號轉換成 8-bit 資料。
// 通訊規格為 115200 baud、8N1。

module uart_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input clk,
    input reset,
    input rx,

    output reg [7:0] rx_data,
    output reg rx_valid
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam IDLE      = 3'd0;
    localparam START_BIT = 3'd1;
    localparam DATA_BITS = 3'd2;
    localparam STOP_BIT  = 3'd3;
    localparam DONE      = 3'd4;

    reg [2:0] state;
    reg [2:0] bit_index;
    reg [31:0] baud_counter;

    // 暫存接收中的資料
    reg [7:0] data_buffer;

    // 外部 RX 訊號的同步暫存器
    reg rx_meta;
    reg rx_sync;

    // 使用兩級 Flip-Flop 同步外部訊號
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end
        else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    // UART 接收 FSM
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state        <= IDLE;
            bit_index    <= 3'd0;
            baud_counter <= 32'd0;
            data_buffer  <= 8'd0;
            rx_data      <= 8'd0;
            rx_valid     <= 1'b0;
        end

        else begin

            // 預設沒有新的有效資料
            rx_valid <= 1'b0;

            case (state)

                // 等待 Start Bit
                IDLE: begin
                    baud_counter <= 0;
                    bit_index <= 0;

                    if (rx_sync == 1'b0) begin
                        state <= START_BIT;
                    end
                end

                // 等待半個 bit，確認 Start Bit
                START_BIT: begin
                    if (baud_counter == CLKS_PER_BIT / 2 - 1) begin
                        baud_counter <= 0;

                        if (rx_sync == 1'b0) begin
                            state <= DATA_BITS;
                        end
                        else begin
                            // 不是有效的 Start Bit
                            state <= IDLE;
                        end
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 依序接收 8 個資料位元
                DATA_BITS: begin
                    if (baud_counter == CLKS_PER_BIT - 1) begin
                        baud_counter <= 0;

                        // UART 從最低位元開始傳送
                        data_buffer[bit_index] <= rx_sync;

                        if (bit_index == 3'd7) begin
                            bit_index <= 0;
                            state <= STOP_BIT;
                        end
                        else begin
                            bit_index <= bit_index + 1;
                        end
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 確認 Stop Bit 是否為 1
                STOP_BIT: begin
                    if (baud_counter == CLKS_PER_BIT - 1) begin
                        baud_counter <= 0;

                        if (rx_sync == 1'b1) begin
                            state <= DONE;
                        end
                        else begin
                            // Stop Bit 錯誤，捨棄資料
                            state <= IDLE;
                        end
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 接收完成，輸出有效資料
                DONE: begin
                    rx_data <= data_buffer;
                    rx_valid <= 1'b1;
                    state <= IDLE;
                end

                default: begin
                    state <= IDLE;
                    baud_counter <= 0;
                    bit_index <= 0;
                end

            endcase
        end
    end

endmodule