// 使用六個七段顯示器呈現遊戲資訊。
// HEX1～HEX0：剩餘時間
// HEX3～HEX2：遊戲模式
// HEX5～HEX4：勝負結果

`include "game_defs.vh"

module seven_seg (
    input [5:0] remaining_time,
    input [5:0] event_time,
    input [2:0] state,
    input [1:0] winner,

    output reg [7:0] HEX0,
    output reg [7:0] HEX1,
    output reg [7:0] HEX2,
    output reg [7:0] HEX3,
    output reg [7:0] HEX4,
    output reg [7:0] HEX5
);

    function [7:0] decode_digit;
        input [3:0] digit;
        begin
            decode_digit = 8'hFF;

            // TODO：定義數字 0～9 的顯示編碼
            // TODO：定義需要使用的英文字母
            // 注意：七段顯示器為 Active-low
        end
    endfunction

    always @(*) begin
        HEX0 = 8'hFF;
        HEX1 = 8'hFF;
        HEX2 = 8'hFF;
        HEX3 = 8'hFF;
        HEX4 = 8'hFF;
        HEX5 = 8'hFF;

        // TODO：將剩餘時間拆成十位數及個位數
        // TODO：顯示遊戲剩餘時間
        // TODO：顯示目前遊戲模式
        // TODO：顯示遊戲勝負
        // TODO：處理等待開始及平手的情況
    end

endmodule