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
        if (reset) begin
            lfsr <= 16'hACE1;
            cooldown <= 0;
            random_event <= `NO_EVENT;
        end else begin
            lfsr <= {lfsr[14:0],
                     lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
            random_event <= `NO_EVENT;

            if (start) begin
                cooldown <= 0;
            end else begin
                if (tick_1s && game_active && cooldown != 0)
                    cooldown <= cooldown - 1'b1;

                if (tick_1s && game_active && state == `NORMAL &&
                    cooldown == 0 && lfsr[3:0] == 4'b0000) begin
                    if (lfsr[4])
                        random_event <= `POWER_EVENT;
                    else
                        random_event <= `FREEZE_EVENT;
                    cooldown <= 6'd8;
                end
            end
        end
    end

endmodule