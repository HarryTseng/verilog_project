// 將 FPGA 內部的 8-bit 資料轉換成 UART 序列訊號，
// 用來將遊戲狀態及結果回傳給外部設備。

module uart_tx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input clk,
    input reset,
    input tx_start,
    input [7:0] tx_data,

    output reg tx,
    output reg tx_busy,
    output reg tx_done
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
    reg [7:0] data_buffer;

    always @(posedge clk or posedge reset) begin

        if (reset) begin
            state        <= IDLE;
            bit_index    <= 0;
            baud_counter <= 0;
            data_buffer  <= 0;

            tx      <= 1'b1;
            tx_busy <= 1'b0;
            tx_done <= 1'b0;
        end

        else begin

            // 預設尚未完成傳送
            tx_done <= 1'b0;

            case (state)

                // 等待傳送指令
                IDLE: begin
                    tx <= 1'b1;
                    tx_busy <= 1'b0;
                    baud_counter <= 0;
                    bit_index <= 0;

                    if (tx_start) begin

                        // 保存這次要傳送的資料
                        data_buffer <= tx_data;

                        // 開始傳送 Start Bit
                        tx <= 1'b0;
                        tx_busy <= 1'b1;
                        state <= START_BIT;
                    end
                end

                // 維持 Start Bit 一個 bit 的時間
                START_BIT: begin
                    if (baud_counter == CLKS_PER_BIT - 1) begin
                        baud_counter <= 0;

                        // 開始傳送最低位元 D0
                        tx <= data_buffer[0];
                        state <= DATA_BITS;
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 依序傳送 8 個資料位元
                DATA_BITS: begin
                    if (baud_counter == CLKS_PER_BIT - 1) begin
                        baud_counter <= 0;

                        if (bit_index == 3'd7) begin

                            // 8 個資料位元已全部傳送
                            bit_index <= 0;

                            // 開始傳送 Stop Bit
                            tx <= 1'b1;
                            state <= STOP_BIT;
                        end
                        else begin

                            // 傳送下一個資料位元
                            bit_index <= bit_index + 1;
                            tx <= data_buffer[bit_index + 1];
                        end
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 維持 Stop Bit 一個 bit 的時間
                STOP_BIT: begin
                    if (baud_counter == CLKS_PER_BIT - 1) begin
                        baud_counter <= 0;
                        state <= DONE;
                    end
                    else begin
                        baud_counter <= baud_counter + 1;
                    end
                end

                // 通知其他 Module 傳送完成
                DONE: begin
                    tx <= 1'b1;
                    tx_busy <= 1'b0;
                    tx_done <= 1'b1;
                    state <= IDLE;
                end

                default: begin
                    state <= IDLE;
                    tx <= 1'b1;
                    tx_busy <= 1'b0;
                    baud_counter <= 0;
                    bit_index <= 0;
                end

            endcase
        end
    end

endmodule