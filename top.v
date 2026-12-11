// 整合所有 Module，負責各個 Module 之間的訊號傳遞。
// SW[0]：Reset
// SW[1]：Start
// SW[2]：Restart
// SW[3]：模式選擇（0 為測試模式，1 為 UART 模式）

`include "game_defs.vh"

module top (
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

    assign clk = MAX10_CLK1_50;

    // 1. 同步 SW[3:0] 輸入訊號（雙暫存器消除跨時脈亞穩態）
    reg [3:0] sw_sync1;
    reg [3:0] sw_sync2;

    always @(posedge clk) begin
        sw_sync1 <= SW[3:0];
        sw_sync2 <= sw_sync1;
    end

    // 2. 根據 SW[0] 產生系統 Reset（高態動作 Active-High）
    assign reset = sw_sync2[0];

    // 3. 偵測 SW[1]（Start）與 SW[2]（Restart）上升沿（單一 clock 脈波）
    reg sw1_prev;
    reg sw2_prev;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            sw1_prev <= 1'b0;
            sw2_prev <= 1'b0;
        end else begin
            sw1_prev <= sw_sync2[1];
            sw2_prev <= sw_sync2[2];
        end
    end

    wire sw_start_pulse   = sw_sync2[1] & ~sw1_prev;
    wire sw_restart_pulse = sw_sync2[2] & ~sw2_prev;

    // 4. 根據 SW[3] 選擇輸入來源（0：測試模式，1：UART 模式）
    wire mode_uart      = sw_sync2[3];
    wire raw_start      = mode_uart ? cmd_start   : sw_start_pulse;
    wire raw_restart    = mode_uart ? cmd_restart : sw_restart_pulse;
    wire raw_red_click  = mode_uart ? cmd_red     : key_red;
    wire raw_blue_click = mode_uart ? cmd_blue    : key_blue;

    // 5. 狀態限制（註：若 game_defs.vh 中的狀態常數名稱不同，請對應替換）
    assign start      = (state == `IDLE)   ? raw_start   : 1'b0;
    assign restart    = (state == `RESULT) ? raw_restart : 1'b0;
    assign red_click  = raw_red_click;
    assign blue_click = raw_blue_click;

    // 每秒脈衝產生器
    tick_generator u_tick (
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
    button_controller u_button (
        .clk(clk),
        .reset(reset),
        .key_n(KEY),
        .red_click(key_red),
        .blue_click(key_blue)
    );

    // UART 接收
    uart_rx u_rx (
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
    status_encoder u_status (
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
    uart_tx u_tx (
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