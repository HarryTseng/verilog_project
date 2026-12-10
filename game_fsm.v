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
        if (reset)
            state <= `IDLE;
        else
            state <= next_state;
    end

    // Block 2：Next State Logic
    always @(*) begin
        next_state = state;

        case (state)
            `IDLE: begin
                if (start)
                    next_state = `NORMAL;
            end

            `NORMAL: begin
                if (game_done || time_up)
                    next_state = `RESULT;
                else if (random_event == `POWER_EVENT)
                    next_state = `FRENZY;
                else if (random_event == `FREEZE_EVENT)
                    next_state = `FREEZE;
            end

            `FRENZY: begin
                if (game_done || time_up)
                    next_state = `RESULT;
                else if (event_done)
                    next_state = `NORMAL;
            end

            `FREEZE: begin
                if (game_done || time_up)
                    next_state = `RESULT;
                else if (event_done)
                    next_state = `NORMAL;
            end

            `RESULT: begin
                if (restart)
                    next_state = `IDLE;
            end

            default: next_state = `IDLE;
        endcase
    end

    // Block 3：Output Logic
    always @(*) begin
        pull_force = 0;
        game_active = 0;

        case (state)
            `NORMAL: begin
                pull_force = 3'sd1;
                game_active = 1;
            end
            `FRENZY: begin
                pull_force = 3'sd2;
                game_active = 1;
            end
            `FREEZE: begin
                pull_force = -3'sd1;
                game_active = 1;
            end
            default: begin
                pull_force = 0;
                game_active = 0;
            end
        endcase
    end

endmodule