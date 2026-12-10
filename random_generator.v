// 使用 LFSR 產生偽隨機數，決定是否觸發特殊事件。
// 只有在 NORMAL 狀態下才可以觸發新事件。

`include "game_defs.vh"

module random_generator (
    input clk,
    input reset,
    input start,
    input tick_1s,
    input game_active,
    input [2:0] state,

    output reg [1:0] random_event
);

    reg [15:0] lfsr;
    reg [5:0] cooldown;

    always @(posedge clk) begin
        // TODO：初始化 LFSR，初始值不可為 0
        // TODO：使用 XOR 及位移更新 LFSR
        // TODO：設定特殊事件的冷卻時間
        // TODO：判斷目前是否允許觸發事件
        // TODO：根據隨機數決定是否觸發事件
        // TODO：決定事件種類
        // TODO：random_event 只維持一個 clock cycle
    end

endmodule