// 接收外部設備透過 UART 傳送的資料，
// 將序列訊號轉換成 8-bit 資料。
// 通訊規格為 115200 baud、8N1。

module uart_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input clk,
    input reset,
    input rx,

    output reg [7:0] rx_data,
    output reg rx_valid
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam IDLE      = 3'd0;
    localparam START_BIT = 3'd1;
    localparam DATA_BITS = 3'd2;
    localparam STOP_BIT  = 3'd3;
    localparam DONE      = 3'd4;

    reg [2:0] state;
    reg [2:0] bit_index;
    reg [31:0] baud_counter;

    // TODO：同步 rx 輸入訊號
    // TODO：初始化 FSM 及暫存器
    // TODO：等待 Start Bit
    // TODO：在 Start Bit 中央確認訊號
    // TODO：依照 Baud Rate 接收資料
    // TODO：依照 LSB First 儲存 8 個位元
    // TODO：確認 Stop Bit
    // TODO：接收完成時產生 rx_valid
    // TODO：處理接收錯誤

endmodule