// 使用板子上的 10 顆 LED 顯示繩子的位置及勝負。
// LED[9] 為紅隊方向，LED[0] 為藍隊方向。

`include "game_defs.vh"

module led_controller (
    input [7:0] position,
    input [2:0] state,
    input [1:0] winner,

    output reg [9:0] led
);
    reg [3:0] led_index;

    always @(*) begin
        led = 10'b0000000000;

        // 將位置 0～200 轉換為 LED 編號
        if (position == 8'd200) begin
            led_index = 4'd0;
        end
        else begin
            led_index = 9 - (position / 20);
        end

        // 根據繩子位置點亮對應的 LED
        if (position == 8'd100) begin
            // 位於中央時，點亮中間兩顆 LED
            led = 10'b0000110000;
        end
        else begin
            led[led_index] = 1'b1;
        end

        // 遊戲結束時，顯示勝負結果
        if (state == `RESULT) begin
            case (winner)

                // 紅隊獲勝，左半部全部亮起
                `RED_WIN: begin
                    led = 10'b1111100000;
                end

                // 藍隊獲勝，右半部全部亮起
                `BLUE_WIN: begin
                    led = 10'b0000011111;
                end

                // 平手，全部 LED 亮起
                `DRAW: begin
                    led = 10'b1111111111;
                end

                default: begin
                    led = 10'b0000000000;
                end

            endcase
        end

        // 等待遊戲開始時，全部 LED 熄滅
        if (state == `IDLE) begin
            led = 10'b0000000000;
        end

    end

endmodule