// 定義遊戲共用的狀態、時間、位置及指令編碼

`ifndef GAME_DEFS_VH
`define GAME_DEFS_VH

// 遊戲狀態
`define IDLE    3'd0
`define NORMAL  3'd1
`define FRENZY  3'd2
`define FREEZE  3'd3
`define RESULT  3'd4

// 遊戲時間（秒）
`define GAME_TIME    6'd60
`define FRENZY_TIME  6'd5
`define FREEZE_TIME  6'd4

// 繩子位置
`define RED_END      8'd0
`define CENTER       8'd100
`define BLUE_END     8'd200

// 勝負結果
`define NO_WINNER    2'b00
`define RED_WIN      2'b01
`define BLUE_WIN     2'b10
`define DRAW         2'b11

// 特殊事件
`define NO_EVENT     2'b00
`define POWER_EVENT  2'b01
`define FREEZE_EVENT 2'b10

// UART 指令
`define CMD_START    8'h01
`define CMD_RED      8'h02
`define CMD_BLUE     8'h03
`define CMD_RESTART  8'h04

`endif