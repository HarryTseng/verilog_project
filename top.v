
// 整合所有 Module，負責各個 Module 之間的訊號傳遞。
// SW[0]：Reset
// SW[1]：Start
// SW[2]：Restart
// SW[3]：模式選擇（0 為測試模式，1 為 UART 模式）

`include "game_defs.vh"

module top #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD_RATE = 115200,
    parameter DEBOUNCE_CYCLES = 1_000_000,
    parameter UPDATE_CYCLES = 5_000_000
)(
    input MAX10_CLK1_50,
    input [1:0] KEY,
    input [9:0] SW,
    input UART_RX,

    output UART_TX,
    output [9:0] LEDR,
    output [7:0] HEX0,
    output [7:0] HEX1,
    output [7:0] HEX2,
    output [7:0] HEX3,
    output [7:0] HEX4,
    output [7:0] HEX5
);

    // 系統訊號
    wire clk;
    wire reset;
    wire tick_1s;

    // 遊戲控制訊號
    wire start;
    wire restart;
    wire red_click;
    wire blue_click;

    // 按鈕訊號
    wire key_red;
    wire key_blue;

    // UART 指令
    wire cmd_start;
    wire cmd_restart;
    wire cmd_red;
    wire cmd_blue;

    // 遊戲狀態
    wire [2:0] state;
    wire signed [2:0] pull_force;
    wire game_active;

    // 位置及勝負
    wire [7:0] position;
    wire [1:0] winner;
    wire game_done;

    // 計時器訊號
    wire [5:0] remaining_time;
    wire [5:0] event_time;
    wire time_up;
    wire event_done;

    // 特殊事件
    wire [1:0] random_event;

    // UART 接收訊號
    wire [7:0] rx_data;
    wire rx_valid;

    // UART 傳送訊號
    wire [7:0] tx_data;
    wire tx_start;
    wire tx_busy;
    wire tx_done;

    // Reset 同步暫存器
    reg [1:0] reset_sync;

    // 開關訊號同步暫存器
    reg [3:1] sw_meta;
    reg [3:1] sw_sync;

    // 保存上一個 clock 的開關狀態
    reg [3:1] sw_previous;

    // 開關上升沿訊號
    wire sw_start;
    wire sw_restart;

    // 操作模式
    wire uart_mode;

    // 使用 FPGA 板子提供的 50 MHz Clock
    assign clk = MAX10_CLK1_50;

    // Reset 非同步啟動、同步解除
    // SW[0] 為 1 時立即 Reset
    // SW[0] 為 0 時等待兩個 clock 解除 Reset
    always @(posedge clk or posedge SW[0]) begin
        if (SW[0]) begin
            reset_sync <= 2'b11;
        end
        else begin
            reset_sync <= {reset_sync[0], 1'b0};
        end
    end

    assign reset = reset_sync[1];

    // 同步外部開關訊號，降低亞穩態風險
    // 同時保存前一個 clock 的開關狀態
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            sw_meta <= 3'b000;
            sw_sync <= 3'b000;
            sw_previous <= 3'b000;
        end
        else begin
            sw_meta <= SW[3:1];
            sw_sync <= sw_meta;
            sw_previous <= sw_sync;
        end
    end

    // 偵測 SW[1] 上升沿，產生一個 clock 的 Start 脈衝
    assign sw_start = sw_sync[1] & ~sw_previous[1];

    // 偵測 SW[2] 上升沿，產生一個 clock 的 Restart 脈衝
    assign sw_restart = sw_sync[2] & ~sw_previous[2];

    // SW[3]：選擇操作模式
    // 0：實體按鈕測試模式
    // 1：UART 手機操作模式
    assign uart_mode = sw_sync[3];

    // 根據模式選擇 Start 訊號來源
    // 只有 IDLE 狀態才接受 Start
    assign start = (state == `IDLE) &&
                   (uart_mode ? cmd_start : sw_start);

    // 根據模式選擇 Restart 訊號來源
    // 只有 RESULT 狀態才接受 Restart
    assign restart = (state == `RESULT) &&
                     (uart_mode ? cmd_restart : sw_restart);

    // 根據模式選擇紅隊及藍隊的點擊訊號
    assign red_click = uart_mode ? cmd_red : key_red;
    assign blue_click = uart_mode ? cmd_blue : key_blue;

    // 每秒脈衝產生器
    tick_generator #(
        .CLK_FREQ(CLK_FREQ)
    ) u_tick (
        .clk(clk),
        .reset(reset),
        .tick_1s(tick_1s)
    );

    // 遊戲狀態控制
    game_fsm u_fsm (
        .clk(clk),
        .reset(reset),
        .start(start),
        .restart(restart),
        .game_done(game_done),
        .time_up(time_up),
        .event_done(event_done),
        .random_event(random_event),
        .state(state),
        .pull_force(pull_force),
        .game_active(game_active)
    );

    // 位置計算及勝負判斷
    position_controller u_position (
        .clk(clk),
        .reset(reset),
        .start(start),
        .game_active(game_active),
        .time_up(time_up),
        .red_click(red_click),
        .blue_click(blue_click),
        .pull_force(pull_force),
        .position(position),
        .winner(winner),
        .game_done(game_done)
    );

    // 遊戲及事件計時
    game_timer u_timer (
        .clk(clk),
        .reset(reset),
        .start(start),
        .tick_1s(tick_1s),
        .game_active(game_active),
        .state(state),
        .remaining_time(remaining_time),
        .event_time(event_time),
        .time_up(time_up),
        .event_done(event_done)
    );

    // 隨機事件產生器
    random_generator u_random (
        .clk(clk),
        .reset(reset),
        .start(start),
        .tick_1s(tick_1s),
        .game_active(game_active),
        .state(state),
        .random_event(random_event)
    );

    // 板子按鈕處理
    button_controller #(
        .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
    ) u_button (
        .clk(clk),
        .reset(reset),
        .key_n(KEY),
        .red_click(key_red),
        .blue_click(key_blue)
    );

    // UART 接收
    uart_rx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_rx (
        .clk(clk),
        .reset(reset),
        .rx(UART_RX),
        .rx_data(rx_data),
        .rx_valid(rx_valid)
    );

    // 指令解析
    command_decoder u_decoder (
        .clk(clk),
        .reset(reset),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .start(cmd_start),
        .restart(cmd_restart),
        .red_click(cmd_red),
        .blue_click(cmd_blue)
    );

    // 遊戲資訊封包
    status_encoder #(
        .UPDATE_CYCLES(UPDATE_CYCLES)
    ) u_status (
        .clk(clk),
        .reset(reset),
        .position(position),
        .state(state),
        .remaining_time(remaining_time),
        .event_time(event_time),
        .winner(winner),
        .tx_busy(tx_busy),
        .tx_done(tx_done),
        .tx_data(tx_data),
        .tx_start(tx_start)
    );

    // UART 傳送
    uart_tx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_tx (
        .clk(clk),
        .reset(reset),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx(UART_TX),
        .tx_busy(tx_busy),
        .tx_done(tx_done)
    );

    // LED 顯示
    led_controller u_led (
        .position(position),
        .state(state),
        .winner(winner),
        .led(LEDR)
    );

    // 七段顯示器
    seven_seg u_hex (
        .remaining_time(remaining_time),
        .event_time(event_time),
        .state(state),
        .winner(winner),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),
        .HEX4(HEX4),
        .HEX5(HEX5)
    );

endmodule