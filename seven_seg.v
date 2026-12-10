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
            case (digit)
                4'd0:decode_digit = 8'b11000000; 
                4'd1:decode_digit = 8'b11111001;
                4'd2:decode_digit = 8'b10100100;
                4'd3:decode_digit = 8'b10110000;
                4'd4:decode_digit = 8'b10011001;
                4'd5:decode_digit = 8'b10010010;
                4'd6:decode_digit = 8'b10000010;
                4'd7:decode_digit = 8'b11111000;
                4'd8:decode_digit = 8'b10000000;
                4'd9:decode_digit = 8'b10010000;
                4'd10:decode_digit = 8'b10101111; // r:red win
                4'd11:decode_digit = 8'b10000011; // b:blue win
                4'd12:decode_digit = 8'b10100001; // d:draw
                4'd13:decode_digit = 8'b10101011; // n:normal
                4'd14:decode_digit = 8'b10001110; // F:frenzy
                4'd15:decode_digit = 8'b10001100; // P:pause(freeze)
                default: decode_digit = 8'hFF;
            endcase
        end
    endfunction

    reg [3:0] tens;
    reg [3:0] ones;

    always @(*) begin
        HEX0 = 8'hFF;
        HEX1 = 8'hFF;
        HEX2 = 8'hFF;
        HEX3 = 8'hFF;
        HEX4 = 8'hFF;
        HEX5 = 8'hFF;

        // TODO：將剩餘時間拆成十位數及個位數
        tens = remaining_time / 10;
        ones = remaining_time % 10;
        // TODO：顯示遊戲剩餘時間
        HEX1 = decode_digit(tens);
        HEX0 = decode_digit(ones);
        // TODO：顯示目前遊戲模式
        case (state)
            `IDLE: begin
                HEX3 = 8'hFF;
                HEX2 = 8'hFF;
            end    

            `NORMAL: begin
                HEX3 = decode_digit(4'd13);
                HEX2 = 8'hFF;
            end

            `FRENZY: begin
                HEX3 = decode_digit(4'd14);
                HEX2 = decode_digit(event_time[3:0]);
            end

            `FREEZE: begin
                HEX3 = decode_digit(4'd15);
                HEX2 = decode_digit(event_time[3:0]);
            end

            `RESULT: begin
                HEX3 = 8'hFF;
                HEX2 = 8'hFF;
            end

            default: begin
                HEX3 = 8'hFF;
                HEX2 = 8'hFF;
            end
        endcase
        // TODO：顯示遊戲勝負
        case (winner)
            `NO_WINNER: begin
                HEX5 = 8'hFF;
                HEX4 = 8'hFF;
            end
            
            `RED_WIN: begin
                HEX5 = decode_digit(4'd10);
                HEX4 = 8'hFF;
            end

            `BLUE_WIN: begin
                HEX5 = decode_digit(4'd11);
                HEX4 = 8'hFF;
            end

            `DRAW: begin
                HEX5 = decode_digit(4'd12);
                HEX4 = 8'hFF;
            end


            default: begin
                HEX5 = 8'hFF;
                HEX4 = 8'hFF;
            end
        endcase

        // TODO：處理等待開始的情況
        if (state == `IDLE) begin
            HEX5 = 8'hFF;
            HEX4 = 8'hFF;
            HEX3 = 8'hFF;
            HEX2 = 8'hFF;
            HEX1 = 8'hFF;
            HEX0 = 8'hFF;
        end
    end

endmodule