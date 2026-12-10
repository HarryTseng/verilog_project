// 將目前的遊戲資訊整理成 UART 封包，
// 回傳給筆電以更新手機及投影幕畫面。

module status_encoder (
    input clk,
    input reset,
    input [7:0] position,
    input [2:0] state,
    input [5:0] remaining_time,
    input [5:0] event_time,
    input [1:0] winner,
    input tx_busy,
    input tx_done,

    output reg [7:0] tx_data,
    output reg tx_start
);

    // TODO：定義回傳封包格式
    // TODO：設定資料回傳頻率
    // TODO：暫存目前的遊戲資訊
    // TODO：將遊戲資訊拆成多個 Byte
    // TODO：確認 UART TX 是否可以傳送
    // TODO：設定 tx_data 並產生 tx_start
    // TODO：等待 tx_done 後傳送下一個 Byte
    // TODO：封包傳送完成後等待下一次更新

endmodule