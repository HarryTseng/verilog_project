// 處理 DE10-Lite 的兩個實體按鈕
// 包含訊號同步、去彈跳及下降沿偵測
// 每次按下按鈕只產生一個 clock cycle 的點擊訊號

module button_controller #(
    parameter DEBOUNCE_CYCLES = 1_000_000
)(
    input clk,
    input reset,
    input [1:0] key_n,

    output reg red_click,
    output reg blue_click
);

    // 外部按鈕訊號同步暫存器
    reg [1:0] key_meta;
    reg [1:0] key_sync;

    // 去彈跳後的穩定按鈕狀態
    reg [1:0] key_stable;

    // 上一個 clock 的穩定按鈕狀態
    reg [1:0] key_previous;

    // 紅隊與藍隊各自的去彈跳計數器
    reg [31:0] red_counter;
    reg [31:0] blue_counter;

    // 第一部分：同步外部按鈕訊號
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            key_meta <= 2'b11;
            key_sync <= 2'b11;
        end
        else begin
            key_meta <= key_n;
            key_sync <= key_meta;
        end
    end

    // 第二部分：按鈕去彈跳
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            key_stable <= 2'b11;
            red_counter <= 0;
            blue_counter <= 0;
        end
        else begin

            // 紅隊按鈕 KEY[0]
            if (key_sync[0] == key_stable[0]) begin

                // 按鈕狀態沒有改變，計數器歸零
                red_counter <= 0;

            end
            else begin

                // 確認新狀態已經持續足夠長的時間
                if (red_counter == DEBOUNCE_CYCLES - 1) begin
                    key_stable[0] <= key_sync[0];
                    red_counter <= 0;
                end
                else begin
                    red_counter <= red_counter + 1;
                end

            end

            // 藍隊按鈕 KEY[1]
            if (key_sync[1] == key_stable[1]) begin

                blue_counter <= 0;

            end
            else begin

                if (blue_counter == DEBOUNCE_CYCLES - 1) begin
                    key_stable[1] <= key_sync[1];
                    blue_counter <= 0;
                end
                else begin
                    blue_counter <= blue_counter + 1;
                end

            end

        end
    end

    // 第三部分：下降沿偵測
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            key_previous <= 2'b11;
            red_click <= 1'b0;
            blue_click <= 1'b0;
        end
        else begin

            // 保存目前的按鈕狀態
            key_previous <= key_stable;

            // 預設沒有點擊
            red_click <= 1'b0;
            blue_click <= 1'b0;

            // KEY[0] 從 1 變成 0，代表紅隊按下按鈕
            if (key_previous[0] == 1'b1 &&
                key_stable[0] == 1'b0) begin

                red_click <= 1'b1;

            end

            // KEY[1] 從 1 變成 0，代表藍隊按下按鈕
            if (key_previous[1] == 1'b1 &&
                key_stable[1] == 1'b0) begin

                blue_click <= 1'b1;

            end

        end
    end

endmodule