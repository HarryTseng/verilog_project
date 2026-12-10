// 將 UART 收到的資料解析成遊戲控制訊號，
// 包含開始遊戲、紅藍隊點擊及重新開始。

`include "game_defs.vh"

module command_decoder (
    input clk,
    input reset,
    input [7:0] rx_data,
    input rx_valid,

    output reg start,
    output reg restart,
    output reg red_click,
    output reg blue_click
);

    always @(posedge clk) begin
        // Reset 時清除所有控制訊號
        if (reset) begin
            start      <= 1'b0;
            restart    <= 1'b0;
            red_click  <= 1'b0;
            blue_click <= 1'b0;
        end

        else begin

            // 每個 clock 預設清除控制訊號
            // 避免一次指令被重複執行
            start      <= 1'b0;
            restart    <= 1'b0;
            red_click  <= 1'b0;
            blue_click <= 1'b0;

            // UART 收到有效資料時才解析指令
            if (rx_valid) begin

                case (rx_data)

                    // 開始遊戲
                    `CMD_START: begin
                        start <= 1'b1;
                    end

                    // 紅隊點擊
                    `CMD_RED: begin
                        red_click <= 1'b1;
                    end

                    // 藍隊點擊
                    `CMD_BLUE: begin
                        blue_click <= 1'b1;
                    end

                    // 重新開始遊戲
                    `CMD_RESTART: begin
                        restart <= 1'b1;
                    end

                    // 忽略未定義的指令
                    default: begin
                        start      <= 1'b0;
                        restart    <= 1'b0;
                        red_click  <= 1'b0;
                        blue_click <= 1'b0;
                    end

                endcase
            end
        end
    end

endmodule