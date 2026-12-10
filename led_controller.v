// 使用板子上的 10 顆 LED 顯示繩子的位置及勝負。
// LED[9] 為紅隊方向，LED[0] 為藍隊方向。

`include "game_defs.vh"

module led_controller (
    input [7:0] position,
    input [2:0] state,
    input [1:0] winner,

    output reg [9:0] led
);

    always @(*) begin
        led = 10'b0;

        // TODO：將位置 0～200 對應至 10 顆 LED
        // TODO：位置為 100 時點亮中央兩顆 LED
        // TODO：根據繩子位置改變亮燈位置
        // TODO：遊戲結束時顯示獲勝隊伍
        // TODO：處理平手時的顯示
    end

endmodule