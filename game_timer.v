// 負責整場遊戲及特殊事件的倒數計時。
// 遊戲時間為 60 秒，雙倍模式 5 秒，紅燈模式 4 秒。

`include "game_defs.vh"

module game_timer (
    input clk,
    input reset,
    input start,
    input tick_1s,
    input game_active,
    input [2:0] state,

    output reg [5:0] remaining_time,
    output reg [5:0] event_time,
    output reg time_up,
    output reg event_done
);

    reg [2:0] previous_state;

    always @(posedge clk) begin
        // TODO：reset 時初始化所有訊號
        // TODO：遊戲開始時設定剩餘時間
        // TODO：每秒將剩餘時間減 1
        // TODO：遊戲時間歸零時設定 time_up
        // TODO：偵測是否進入特殊事件狀態
        // TODO：設定特殊事件的持續時間
        // TODO：特殊事件進行時倒數
        // TODO：事件時間結束時產生 event_done
        // TODO：避免計時器溢位
        // TODO：更新 previous_state
    end

endmodule