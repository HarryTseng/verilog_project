// 根據紅藍隊的點擊及力量計算繩子的位置，並判斷勝負。
// 位置範圍為 0～200，100 為中央。
// 紅隊往 0 移動，藍隊往 200 移動。

`include "game_defs.vh"

module position_controller (
    input clk,
    input reset,
    input start,
    input game_active,
    input time_up,
    input red_click,
    input blue_click,
    input signed [2:0] pull_force,

    output reg [7:0] position,
    output reg [1:0] winner,
    output reg game_done
);

    reg signed [9:0] next_position;

    always @(*) begin
        // TODO：將 position 轉換為有號數
        // TODO：紅隊點擊時減去 pull_force
        // TODO：藍隊點擊時加上 pull_force
        // TODO：處理雙方同時點擊的情況
        // TODO：沒有點擊時維持原本位置
    end

    always @(posedge clk) begin
        // TODO：reset 時將位置設為 100
        // TODO：開始新遊戲時清除上一場結果
        // TODO：遊戲進行中才更新位置
        // TODO：限制位置範圍為 0～200
        // TODO：到達任一終點時判斷勝負
        // TODO：時間結束時依照位置判斷勝負
        // TODO：處理平手的情況
        // TODO：遊戲結束後鎖定結果
    end

endmodule