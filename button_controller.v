// 處理板子上的 KEY 訊號，包含同步、去彈跳及按下偵測。
// 手機通訊尚未完成前，用兩個 KEY 模擬紅藍隊操作。

module button_controller #(
    parameter DEBOUNCE_CYCLES = 1_000_000
)(
    input clk,
    input reset,
    input [1:0] key_n,

    output reg red_click,
    output reg blue_click
);

    // TODO：宣告訊號同步所需的暫存器
    // TODO：宣告去彈跳所需的計數器
    // TODO：使用兩級 Flip-Flop 同步 KEY 訊號
    // TODO：處理按鈕去彈跳
    // TODO：偵測按鈕下降沿
    // TODO：KEY[0] 按下時產生 red_click
    // TODO：KEY[1] 按下時產生 blue_click
    // TODO：每次按下只產生一個 clock cycle 的脈衝

endmodule