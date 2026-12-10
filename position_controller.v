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
        next_position = $signed({2'b00, position});

        if (red_click && !blue_click)
            next_position = next_position - pull_force;
        else if (blue_click && !red_click)
            next_position = next_position + pull_force;
    end

    always @(posedge clk) begin
        if (reset) begin
            position <= `CENTER;
            winner <= `NO_WINNER;
            game_done <= 1'b0;
        end else if (start) begin
            position <= `CENTER;
            winner <= `NO_WINNER;
            game_done <= 1'b0;
        end else if (game_active && !game_done) begin
            if (time_up) begin
                game_done <= 1'b1;
                if (position < `CENTER)
                    winner <= `RED_WIN;
                else if (position > `CENTER)
                    winner <= `BLUE_WIN;
                else
                    winner <= `DRAW;
            end else if (red_click ^ blue_click) begin
                if (next_position <= `RED_END) begin
                    position <= `RED_END;
                    winner <= `RED_WIN;
                    game_done <= 1'b1;
                end else if (next_position >= `BLUE_END) begin
                    position <= `BLUE_END;
                    winner <= `BLUE_WIN;
                    game_done <= 1'b1;
                end else begin
                    position <= next_position[7:0];
                end
            end
        end
    end

endmodule