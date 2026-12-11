# 數位拔河網頁端

## 本機模擬

請在專案根目錄執行伺服器；網頁檔案放在 `front_end/`。

macOS / Linux：

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python server.py
```

手機加入網址會在啟動時印出；投影畫面網址是在同一個網址後加上 `/display`。預設不連 FPGA，使用模擬模式，可直接測試分隊、計時、點擊及結果畫面。

若要讓同一個區域網路的手機掃 QR Code，請確認筆電和手機連到同一個網路，並允許防火牆接收 TCP 8000 連線。若自動偵測的網址不正確，可指定：

```sh
python server.py --public-url http://<筆電區域網路IP>:8000
```

## FPGA / LinkIt 連線

```sh
python server.py --serial-port /dev/cu.usbmodemXXXX \
  --public-url http://<筆電區域網路IP>:8000
```

<!-- `communication.py` 以 115200 baud 開啟 LinkIt 的 USB 序列埠，送出單一原始 byte 指令：`01` 開始、`02` 紅隊點擊、`03` 藍隊點擊、`04` 重新開始。根目錄的 `bridge.ino` 使用 LinkIt 的 `Serial` 接收電腦指令、`Serial1` 連接 FPGA，並把 FPGA 的 `AA` 開頭六-byte 狀態封包轉成 UTF-8 JSON Lines，例如：

```json
{"type":"status","position":100,"state":1,"remaining_time":60,"event_time":0,"winner":0}
``` -->

### LinkIt 接線與使用

- 將 LinkIt 的 UART1 TX 接到 DE10-Lite 的 `UART_RX`，UART1 RX 接到 `UART_TX`，並共接 GND。兩端使用 3.3V UART 訊號，不要把 5V 接到 FPGA I/O。
- 以 LinkIt 7697 Arduino board package 編譯並燒錄 `bridge.ino`。電腦透過 LinkIt USB 埠與 `Serial` 通訊；FPGA 請使用 LinkIt 的 UART1 腳位及 `Serial1`。
- LinkIt USB 埠會作為電腦的序列埠；啟動 `server.py --serial-port ...` 時選擇該埠。伺服器和 FPGA UART baud rate 都是 115200、8N1。
- DE10-Lite 的 SW[3] 必須設為 1，才能由 UART 指令控制遊戲。FPGA 的 UART 腳位仍需依實際 DE10-Lite 腳位配置設定 Quartus pin assignment。

未指定序列埠時，伺服器使用模擬模式。LinkIt 韌體只做協定轉送與格式轉換；遊戲狀態仍由 FPGA 邏輯計算。

## 測試

```sh
python -m unittest -v test_server
```
