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

`communication.py` 以 115200 baud 開啟序列埠，送出單一原始 byte 指令：`01` 開始、`02` 紅隊點擊、`03` 藍隊點擊、`04` 重新開始。LinkIt bridge 必須把這些 bytes 轉送給 FPGA，並以 UTF-8 JSON Lines 回傳狀態，例如：

```json
{"type":"status","position":100,"state":1,"remaining_time":60,"event_time":0,"winner":0}
```

目前 FPGA 的 `status_encoder.v` 和 LinkIt `bridge.ino` 尚未實作，因此硬體模式需要先讓兩端符合上述回傳格式，才能取得完整即時狀態。未指定序列埠時使用模擬模式。

## 測試

```sh
python -m unittest -v test_server
```
