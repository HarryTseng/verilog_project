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
    if (reset) begin
        remaining_time <= 0;
        event_time <= 0;
        time_up <= 1'b0;
        event_done <= 1'b0;
        previous_state <= `IDLE;
    end else begin
        time_up <= 1'b0;
        event_done <= 1'b0;
        previous_state <= state;

        if (start) begin
            remaining_time <= `GAME_TIME;
            event_time <= 0;
        end else begin
            if (game_active && tick_1s && remaining_time != 0) begin
                remaining_time <= remaining_time - 1'b1;
                if (remaining_time == 1)
                    time_up <= 1'b1;
            end

            if (state == `FRENZY && previous_state != `FRENZY) begin
                event_time <= `FRENZY_TIME;
            end else if (state == `FREEZE && previous_state != `FREEZE) begin
                event_time <= `FREEZE_TIME;
            end else if (state == `FRENZY || state == `FREEZE) begin
                if (tick_1s && event_time != 0) begin
                    event_time <= event_time - 1'b1;
                    if (event_time == 1)
                        event_done <= 1'b1;
                end
            end else begin
                event_time <= 0;
            end
        end
    end
    end
endmodule