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

    always @(posedge clk or posedge reset) begin

        // TODO：reset 時清除計數器
        if (reset) begin
            counter <= 0;
            tick_1s <= 1'b0;
        end
        
        else begin

            // 預設不產生 Pulse
            tick_1s <= 1'b0;

            // 經過一秒
            if (counter == CLK_FREQ - 1) begin
                counter <= 0;   // TODO：計數到 CLK_FREQ - 1 時歸零
                tick_1s <= 1'b1;   // TODO：產生一個 clock cycle 的 tick_1s
            end
            // TODO：每個 clock cycle 將 counter 加 1
            else begin
                counter <= counter + 1;
            end

        end
    end

endmodule