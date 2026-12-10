// 將 50 MHz 的時脈轉換為每秒一次的脈衝，
// 提供遊戲計時器及隨機事件產生器使用。

module tick_generator #(
    parameter CLK_FREQ = 50_000_000
)(
    input clk,
    input reset,

    output reg tick_1s
);

    reg [25:0] counter;

    always @(posedge clk) begin
        // TODO：reset 時清除計數器
        // TODO：每個 clock cycle 將 counter 加 1
        // TODO：計數到 CLK_FREQ - 1 時歸零
        // TODO：產生一個 clock cycle 的 tick_1s
    end

endmodule