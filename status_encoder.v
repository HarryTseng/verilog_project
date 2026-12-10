// 將目前的遊戲資訊整理成 UART 封包，
// 回傳給筆電以更新手機及投影幕畫面。

module status_encoder #(
    parameter UPDATE_CYCLES = 5_000_000
)(
    input clk,
    input reset,
    input [7:0] position,
    input [2:0] state,
    input [5:0] remaining_time,
    input [5:0] event_time,
    input [1:0] winner,
    input tx_busy,
    input tx_done,

    output reg [7:0] tx_data,
    output reg tx_start
);

    // TODO：定義回傳封包格式
    // TODO：設定資料回傳頻率
    // TODO：暫存目前的遊戲資訊
    // TODO：將遊戲資訊拆成多個 Byte
    // TODO：確認 UART TX 是否可以傳送
    // TODO：設定 tx_data 並產生 tx_start
    // TODO：等待 tx_done 後傳送下一個 Byte
    // TODO：封包傳送完成後等待下一次更新

    // FSM 狀態定義
    localparam IDLE      = 2'd0;
    localparam SEND_BYTE = 2'd1;
    localparam WAIT_DONE = 2'd2;
    localparam NEXT_BYTE = 2'd3;

    reg [1:0] encoder_state;

    // 計算遊戲資訊更新間隔
    reg [31:0] update_counter;

    // 記錄目前傳送第幾個 byte
    reg [2:0] byte_index;

    // 暫存同一時間點的遊戲資訊
    reg [7:0] position_buffer;
    reg [2:0] state_buffer;
    reg [5:0] time_buffer;
    reg [5:0] event_buffer;
    reg [1:0] winner_buffer;

    always @(posedge clk or posedge reset) begin

        if (reset) begin
            encoder_state <= IDLE;
            update_counter <= 0;
            byte_index <= 0;

            position_buffer <= 0;
            state_buffer <= 0;
            time_buffer <= 0;
            event_buffer <= 0;
            winner_buffer <= 0;

            tx_data <= 0;
            tx_start <= 0;
        end

        else begin

            // tx_start 預設為 0，只產生一個 clock 的脈衝
            tx_start <= 1'b0;

            case (encoder_state)

                // 等待下一次更新
                IDLE: begin

                    if (update_counter == UPDATE_CYCLES - 1) begin

                        update_counter <= 0;
                        byte_index <= 0;

                        // 保存目前所有遊戲資訊
                        position_buffer <= position;
                        state_buffer <= state;
                        time_buffer <= remaining_time;
                        event_buffer <= event_time;
                        winner_buffer <= winner;

                        encoder_state <= SEND_BYTE;
                    end
                    else begin
                        update_counter <= update_counter + 1;
                    end
                end

                // 將目前的 byte 交給 uart_tx
                SEND_BYTE: begin

                    // 確認 UART 沒有正在傳送
                    if (!tx_busy) begin

                        case (byte_index)

                            // 封包開頭標記
                            3'd0: tx_data <= 8'hAA;

                            // 拔河位置
                            3'd1: tx_data <= position_buffer;

                            // 遊戲狀態
                            3'd2: tx_data <= {5'b0, state_buffer};

                            // 剩餘時間
                            3'd3: tx_data <= {2'b0, time_buffer};

                            // 特殊事件時間
                            3'd4: tx_data <= {2'b0, event_buffer};

                            // 獲勝隊伍
                            3'd5: tx_data <= {6'b0, winner_buffer};

                            default: tx_data <= 8'd0;

                        endcase

                        // 通知 UART 開始傳送
                        tx_start <= 1'b1;

                        encoder_state <= WAIT_DONE;
                    end
                end

                // 等待目前的 byte 傳送完成
                WAIT_DONE: begin

                    if (tx_done) begin
                        encoder_state <= NEXT_BYTE;
                    end
                end

                // 判斷是否還有下一個 byte
                NEXT_BYTE: begin

                    if (byte_index == 3'd5) begin

                        // 6 bytes 已全部傳送
                        byte_index <= 0;
                        encoder_state <= IDLE;
                    end
                    else begin

                        // 準備傳送下一個 byte
                        byte_index <= byte_index + 1;
                        encoder_state <= SEND_BYTE;
                    end
                end

                default: begin
                    encoder_state <= IDLE;
                    update_counter <= 0;
                    byte_index <= 0;
                end

            endcase
        end
    end

endmodule