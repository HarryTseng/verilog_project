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
        // TODO：reset 時清除所有輸出
        // TODO：每個 clock cycle 預設清除輸出
        // TODO：rx_valid 為 1 時才解析指令
        // TODO：根據指令產生對應的控制訊號
        // TODO：忽略未定義的指令
    end

endmodule