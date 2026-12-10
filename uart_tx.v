// 將 FPGA 內部的 8-bit 資料轉換成 UART 序列訊號，
// 用來將遊戲狀態及結果回傳給外部設備。

module uart_tx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input clk,
    input reset,
    input tx_start,
    input [7:0] tx_data,

    output reg tx,
    output reg tx_busy,
    output reg tx_done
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
    reg [7:0] data_buffer;

    // TODO：初始化 FSM 及暫存器
    // TODO：IDLE 時將 tx 維持為 1
    // TODO：收到 tx_start 且未忙碌時儲存 tx_data
    // TODO：開始傳送時設定 tx_busy
    // TODO：傳送 Start Bit
    // TODO：依照 LSB First 傳送 8 個位元
    // TODO：傳送 Stop Bit
    // TODO：傳送完成後清除 tx_busy
    // TODO：產生 tx_done 脈衝
    // TODO：返回 IDLE

endmodule