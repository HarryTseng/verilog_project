// 控制遊戲狀態的切換，並根據目前狀態決定每次點擊的力量。
// 正常模式 +1、雙倍模式 +2、紅燈模式 -1。

`include "game_defs.vh"

module game_fsm (
    input clk,
    input reset,
    input start,
    input restart,
    input game_done,
    input time_up,
    input event_done,
    input [1:0] random_event,

    output reg [2:0] state,
    output reg signed [2:0] pull_force,
    output reg game_active
);

    reg [2:0] next_state;

    // Block 1：State Register
    always @(posedge clk) begin
        // TODO：reset 時回到 IDLE
        // TODO：更新目前狀態
    end

    // Block 2：Next State Logic
    always @(*) begin
        next_state = state;

        case (state)
            `IDLE: begin
                // TODO：收到 start 後進入 NORMAL
            end

            `NORMAL: begin
                // TODO：判斷遊戲是否結束
                // TODO：判斷是否觸發特殊事件
            end

            `FRENZY: begin
                // TODO：判斷遊戲是否結束
                // TODO：事件結束後回到 NORMAL
            end

            `FREEZE: begin
                // TODO：判斷遊戲是否結束
                // TODO：事件結束後回到 NORMAL
            end

            `RESULT: begin
                // TODO：收到 restart 後回到 IDLE
            end

            default: next_state = `IDLE;
        endcase
    end

    // Block 3：Output Logic
    always @(*) begin
        pull_force = 0;
        game_active = 0;

        // TODO：根據 state 設定 pull_force
        // TODO：設定遊戲是否正在進行
    end

endmodule