`timescale 1ns/1ps
`include "game_defs.vh"

module tb_top;

    // 模擬參數
    // 縮短計時、UART 傳輸及按鈕去彈跳所需的週期
    localparam CLK_FREQ = 10000;
    localparam BAUD_RATE = 1000;
    localparam DEBOUNCE_CYCLES = 5;
    localparam UPDATE_CYCLES = 100;

    localparam CLK_PERIOD = 20;
    localparam BIT_TIME =
        (CLK_FREQ / BAUD_RATE) * CLK_PERIOD;

    // FPGA 輸入訊號
    reg MAX10_CLK1_50;
    reg [1:0] KEY;
    reg [9:0] SW;
    reg UART_RX;

    // FPGA 輸出訊號
    wire UART_TX;
    wire [9:0] LEDR;
    wire [7:0] HEX0;
    wire [7:0] HEX1;
    wire [7:0] HEX2;
    wire [7:0] HEX3;
    wire [7:0] HEX4;
    wire [7:0] HEX5;

    // 測試結果統計
    integer pass_count;
    integer fail_count;
    integer i;

    // UART 回傳資料
    wire [7:0] received_data;
    wire received_valid;

    // 儲存 UART 封包
    reg [7:0] packet [0:5];
    reg [7:0] last_packet [0:5];

    integer packet_index;
    integer packet_count;
    integer j;

    // 實例化整個拔河遊戲系統
    top dut (
        .MAX10_CLK1_50(MAX10_CLK1_50),
        .KEY(KEY),
        .SW(SW),
        .UART_RX(UART_RX),
        .UART_TX(UART_TX),
        .LEDR(LEDR),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),
        .HEX4(HEX4),
        .HEX5(HEX5)
    );

    // 覆寫子 Module 的參數
    // 只影響本次模擬，不修改原本的 RTL
    defparam dut.u_tick.CLK_FREQ = CLK_FREQ;

    defparam dut.u_button.DEBOUNCE_CYCLES =
        DEBOUNCE_CYCLES;

    defparam dut.u_rx.CLK_FREQ = CLK_FREQ;
    defparam dut.u_rx.BAUD_RATE = BAUD_RATE;

    defparam dut.u_tx.CLK_FREQ = CLK_FREQ;
    defparam dut.u_tx.BAUD_RATE = BAUD_RATE;

    defparam dut.u_status.UPDATE_CYCLES =
        UPDATE_CYCLES;

    // 額外的 UART Receiver
    // 模擬電腦接收 FPGA 傳回的遊戲資訊
    uart_rx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_monitor (
        .clk(MAX10_CLK1_50),
        .reset(dut.reset),
        .rx(UART_TX),
        .rx_data(received_data),
        .rx_valid(received_valid)
    );

    // 產生 50 MHz Clock
    initial begin
        MAX10_CLK1_50 = 0;

        forever #(CLK_PERIOD / 2)
            MAX10_CLK1_50 = ~MAX10_CLK1_50;
    end

    // 接收 FPGA 傳出的 UART 封包
    // 封包格式：
    // [AA, position, state, remaining_time,
    //  event_time, winner]
    always @(posedge MAX10_CLK1_50
             or posedge dut.reset) begin

        if (dut.reset) begin
            packet_index <= 0;
            packet_count <= 0;

            for (j = 0; j < 6; j = j + 1) begin
                packet[j] <= 0;
                last_packet[j] <= 0;
            end
        end
        else if (received_valid) begin

            // 等待封包開頭
            if (packet_index == 0) begin
                if (received_data == 8'hAA) begin
                    packet[0] <= received_data;
                    packet_index <= 1;
                end
            end
            else begin
                packet[packet_index] <= received_data;

                // 收到完整的六個 Bytes
                if (packet_index == 5) begin
                    packet_index <= 0;
                    packet_count <= packet_count + 1;

                    // 保存完整封包，避免被下一個封包覆蓋
                    for (j = 0; j < 5; j = j + 1)
                        last_packet[j] <= packet[j];

                    last_packet[5] <= received_data;
                end
                else begin
                    packet_index <= packet_index + 1;
                end
            end
        end
    end

    // 等待指定數量的 Clock
    task wait_cycles;
        input integer cycles;

        begin
            repeat (cycles)
                @(posedge MAX10_CLK1_50);

            #1;
        end
    endtask

    // 自動檢查測試結果
    task check;
        input condition;
        input [8*100-1:0] test_name;

        begin
            if (condition === 1'b1) begin
                pass_count = pass_count + 1;
                $display("[PASS] %0s", test_name);
            end
            else begin
                fail_count = fail_count + 1;
                $display("[FAIL] %0s", test_name);

                // 印出目前狀態，方便除錯
                $display(
                    "State=%d Position=%d Time=%d Winner=%d",
                    dut.state,
                    dut.position,
                    dut.remaining_time,
                    dut.winner
                );
            end
        end
    endtask

    // 系統 Reset
    task reset_system;
        begin
            @(negedge MAX10_CLK1_50);

            KEY = 2'b11;
            UART_RX = 1'b1;
            SW = 10'b0000000001;

            // 等待 SW 同步及 Reset 完成
            wait_cycles(10);

            @(negedge MAX10_CLK1_50);
            SW[0] = 0;

            wait_cycles(10);
        end
    endtask

    // 使用 SW[1] 開始遊戲
    task start_game;
        begin
            @(negedge MAX10_CLK1_50);
            SW[1] = 1;

            wait_cycles(10);

            @(negedge MAX10_CLK1_50);
            SW[1] = 0;

            wait_cycles(10);
        end
    endtask

    // 使用 SW[2] 重新開始
    task restart_game;
        begin
            @(negedge MAX10_CLK1_50);
            SW[2] = 1;

            wait_cycles(10);

            @(negedge MAX10_CLK1_50);
            SW[2] = 0;

            wait_cycles(10);
        end
    endtask

    // 模擬紅隊按下一次按鈕
    // KEY 為 Active-Low
    task press_red;
        begin
            @(negedge MAX10_CLK1_50);
            KEY[0] = 0;

            wait_cycles(15);

            @(negedge MAX10_CLK1_50);
            KEY[0] = 1;

            wait_cycles(15);
        end
    endtask

    // 模擬藍隊按下一次按鈕
    task press_blue;
        begin
            @(negedge MAX10_CLK1_50);
            KEY[1] = 0;

            wait_cycles(15);

            @(negedge MAX10_CLK1_50);
            KEY[1] = 1;

            wait_cycles(15);
        end
    endtask

    // 模擬紅藍兩隊同時按下按鈕
    task press_both;
        begin
            @(negedge MAX10_CLK1_50);
            KEY = 2'b00;

            wait_cycles(15);

            @(negedge MAX10_CLK1_50);
            KEY = 2'b11;

            wait_cycles(15);
        end
    endtask

    // 模擬電腦傳送一個 UART Byte
    // UART 格式：8N1
    task send_uart;
        input [7:0] data;
        integer bit_index;

        begin
            @(negedge MAX10_CLK1_50);

            // Start Bit
            UART_RX = 0;
            #(BIT_TIME);

            // 8 個 Data Bits，從 LSB 開始
            for (bit_index = 0;
                 bit_index < 8;
                 bit_index = bit_index + 1) begin

                UART_RX = data[bit_index];
                #(BIT_TIME);
            end

            // Stop Bit
            UART_RX = 1;
            #(BIT_TIME);

            wait_cycles(10);
        end
    endtask

    // 等待遊戲結束
    // 設定等待上限，避免無限等待
    task wait_game_result;
        integer timeout;

        begin
            timeout = 0;

            while ((dut.state !== `RESULT) &&
                   (timeout < CLK_FREQ * 65)) begin

                wait_cycles(1);
                timeout = timeout + 1;
            end

            wait_cycles(5);
        end
    endtask

    // 等待指定數量的新 UART 封包
    task wait_packets;
        input integer number;
        integer target;
        integer timeout;

        begin
            target = packet_count + number;
            timeout = 0;

            while ((packet_count < target) &&
                   (timeout < 10000)) begin

                wait_cycles(1);
                timeout = timeout + 1;
            end

            check(
                packet_count >= target,
                "UART packets received"
            );
        end
    endtask

    // 主要測試流程
    initial begin

        // 初始化
        KEY = 2'b11;
        SW = 0;
        UART_RX = 1;

        pass_count = 0;
        fail_count = 0;

        // 產生波形檔案
        $dumpfile("tb_top.vcd");
        $dumpvars(0, tb_top);

        $display("================================");
        $display("PULL PARTY Integration Test");
        $display("================================");

        // 暫時停用隨機事件
        // 避免隨機事件干擾一般遊戲測試
        force dut.random_event = `NO_EVENT;

        // TC01：系統 Reset
        $display("\nTC01: System Reset");

        reset_system;

        check(dut.state == `IDLE,
              "Reset state is IDLE");

        check(dut.position == 100,
              "Reset position is 100");

        check(dut.winner == `NO_WINNER,
              "Reset clears winner");

        check(LEDR == 10'b0000000000,
              "LEDs are off in IDLE");

        check(
            {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0}
            == 48'hFFFFFFFFFFFF,
            "Seven segments are off in IDLE"
        );

        // TC02：開始遊戲
        $display("\nTC02: Start Game");

        start_game;

        check(dut.state == `NORMAL,
              "Start enters NORMAL");

        check(dut.game_active == 1,
              "Game is active");

        check(dut.remaining_time == 60,
              "Initial game time is 60");

        check(dut.position == 100,
              "Initial position is 100");

        check(dut.pull_force == 1,
              "NORMAL force is 1");

        check(LEDR == 10'b0000110000,
              "LEDs display center position");

        check(HEX1 == 8'h82 && HEX0 == 8'hC0,
              "Seven segments display 60");

        check(HEX3 == 8'hAB,
              "Seven segment displays NORMAL");

        // TC03：紅隊點擊
        $display("\nTC03: Red Click");

        press_red;

        check(dut.position == 99,
              "Red click decreases position");

        // TC04：藍隊點擊
        $display("\nTC04: Blue Click");

        press_blue;

        check(dut.position == 100,
              "Blue click increases position");

        // TC05：按鈕長按
        $display("\nTC05: Button Hold");

        @(negedge MAX10_CLK1_50);
        KEY[0] = 0;

        wait_cycles(100);

        check(dut.position == 99,
              "Holding button counts only once");

        @(negedge MAX10_CLK1_50);
        KEY[0] = 1;

        wait_cycles(15);

        press_blue;

        check(dut.position == 100,
              "Position returns to center");

        // TC06：兩隊同時按下
        $display("\nTC06: Simultaneous Click");

        press_both;

        check(dut.position == 100,
              "Simultaneous clicks cancel out");

        // TC07：遊戲中再次 Start
        $display("\nTC07: Invalid Start and Restart");

        press_red;

        start_game;

        check(dut.position == 99,
              "Start ignored during game");

        restart_game;

        check(dut.state == `NORMAL,
              "Restart ignored during game");

        check(dut.position == 99,
              "Restart does not reset position");

        press_blue;

        // TC08：FRENZY 模式
        $display("\nTC08: FRENZY Mode");

        @(negedge MAX10_CLK1_50);
        force dut.random_event = `POWER_EVENT;

        wait_cycles(3);

        force dut.random_event = `NO_EVENT;

        check(dut.state == `FRENZY,
              "FSM enters FRENZY");

        check(dut.pull_force == 2,
              "FRENZY force is 2");

        check(dut.event_time == 5,
              "FRENZY event time is 5");

        check(HEX3 == 8'h8E,
              "Seven segment displays FRENZY");

        press_red;

        check(dut.position == 98,
              "FRENZY red click moves 2 positions");

        press_blue;

        check(dut.position == 100,
              "FRENZY blue click moves 2 positions");

        // 等待 FRENZY 結束
        wait_cycles(CLK_FREQ * 6);

        check(dut.state == `NORMAL,
              "FRENZY returns to NORMAL");

        check(dut.pull_force == 1,
              "Pull force returns to 1");

        // TC09：FREEZE 模式
        $display("\nTC09: FREEZE Mode");

        @(negedge MAX10_CLK1_50);
        force dut.random_event = `FREEZE_EVENT;

        wait_cycles(3);

        force dut.random_event = `NO_EVENT;

        check(dut.state == `FREEZE,
              "FSM enters FREEZE");

        check($signed(dut.pull_force) == -1,
              "FREEZE force is -1");

        check(dut.event_time == 4,
              "FREEZE event time is 4");

        check(HEX3 == 8'h8C,
              "Seven segment displays FREEZE");

        press_red;

        check(dut.position == 101,
              "FREEZE reverses red click");

        press_blue;

        check(dut.position == 100,
              "FREEZE reverses blue click");

        // 等待 FREEZE 結束
        wait_cycles(CLK_FREQ * 5);

        check(dut.state == `NORMAL,
              "FREEZE returns to NORMAL");

        check(dut.pull_force == 1,
              "Pull force returns to 1");

        // TC10：紅隊獲勝
        $display("\nTC10: Red Team Wins");

        for (i = 0; i < 100; i = i + 1)
            press_red;

        wait_cycles(10);

        check(dut.position == 0,
              "Position reaches red boundary");

        check(dut.winner == `RED_WIN,
              "Red team wins");

        check(dut.state == `RESULT,
              "FSM enters RESULT");

        check(LEDR == 10'b1111100000,
              "Red winner LED pattern");

        check(HEX5 == 8'hAF,
              "Seven segment displays red winner");

        // 遊戲結束後不能繼續移動
        press_blue;

        check(dut.position == 0,
              "Position locked after game ends");

        // TC11：Restart
        $display("\nTC11: Restart");

        restart_game;

        check(dut.state == `IDLE,
              "Restart returns to IDLE");

        check(LEDR == 10'b0000000000,
              "LEDs are off after restart");

        start_game;

        check(dut.position == 100,
              "New game resets position");

        check(dut.winner == `NO_WINNER,
              "New game clears previous winner");

        check(dut.remaining_time == 60,
              "New game resets timer");

        // TC12：藍隊獲勝
        $display("\nTC12: Blue Team Wins");

        for (i = 0; i < 100; i = i + 1)
            press_blue;

        wait_cycles(10);

        check(dut.position == 200,
              "Position reaches blue boundary");

        check(dut.winner == `BLUE_WIN,
              "Blue team wins");

        check(dut.state == `RESULT,
              "FSM enters RESULT");

        check(LEDR == 10'b0000011111,
              "Blue winner LED pattern");

        check(HEX5 == 8'h83,
              "Seven segment displays blue winner");

        // TC13：時間耗盡，平手
        $display("\nTC13: Timeout Draw");

        reset_system;
        start_game;

        wait_game_result;

        check(dut.remaining_time == 0,
              "Game timer reaches zero");

        check(dut.state == `RESULT,
              "Timeout enters RESULT");

        check(dut.position == 100,
              "Draw position is 100");

        check(dut.winner == `DRAW,
              "Timeout at center is DRAW");

        check(LEDR == 10'b1111111111,
              "Draw LED pattern");

        check(HEX5 == 8'hA1,
              "Seven segment displays draw");

        // TC14：時間耗盡，紅隊領先
        $display("\nTC14: Timeout Red Win");

        reset_system;
        start_game;

        for (i = 0; i < 10; i = i + 1)
            press_red;

        check(dut.position == 90,
              "Red team leads before timeout");

        wait_game_result;

        check(dut.state == `RESULT,
              "Timeout enters RESULT");

        check(dut.remaining_time == 0,
              "Timer reaches zero");

        check(dut.winner == `RED_WIN,
              "Red team wins by timeout");

        // TC15：時間耗盡，藍隊領先
        $display("\nTC15: Timeout Blue Win");

        reset_system;
        start_game;

        for (i = 0; i < 10; i = i + 1)
            press_blue;

        check(dut.position == 110,
              "Blue team leads before timeout");

        wait_game_result;

        check(dut.state == `RESULT,
              "Timeout enters RESULT");

        check(dut.remaining_time == 0,
              "Timer reaches zero");

        check(dut.winner == `BLUE_WIN,
              "Blue team wins by timeout");

        // TC16：UART 模式切換
        $display("\nTC16: UART Mode");

        reset_system;

        @(negedge MAX10_CLK1_50);
        SW[3] = 1;

        wait_cycles(10);

        check(dut.state == `IDLE,
              "UART mode starts in IDLE");

        // UART 模式下，SW Start 應被忽略
        start_game;

        check(dut.state == `IDLE,
              "Physical start ignored in UART mode");

        // 傳送 UART Start 指令
        send_uart(`CMD_START);

        check(dut.state == `NORMAL,
              "UART start enters NORMAL");

        check(dut.position == 100,
              "UART start initializes position");

        // TC17：UART 紅藍隊點擊
        $display("\nTC17: UART Click Commands");

        send_uart(`CMD_RED);

        check(dut.position == 99,
              "UART red click decreases position");

        send_uart(`CMD_BLUE);

        check(dut.position == 100,
              "UART blue click increases position");

        // 測試連續 UART 指令
        for (i = 0; i < 5; i = i + 1)
            send_uart(`CMD_RED);

        check(dut.position == 95,
              "Five UART red clicks move five positions");

        // UART 模式下，實體按鈕應被忽略
        press_blue;

        check(dut.position == 95,
              "Physical button ignored in UART mode");

        // 無效指令應被忽略
        send_uart(8'hFF);

        check(dut.position == 95,
              "Invalid UART command ignored");

        // 遊戲中再次 Start 應被忽略
        send_uart(`CMD_START);

        check(dut.position == 95,
              "Repeated UART start ignored");

        // 遊戲中 Restart 應被忽略
        send_uart(`CMD_RESTART);

        check(dut.state == `NORMAL,
              "UART restart ignored during game");

        // TC18：UART 狀態回傳
        $display("\nTC18: UART Status Packet");

        // 等待兩個完整封包
        // 避免讀到位置改變前的舊封包
        wait_packets(2);

        check(last_packet[0] == 8'hAA,
              "Packet header is AA");

        check(last_packet[1] == 95,
              "Packet position is correct");

        check(last_packet[2] == `NORMAL,
              "Packet state is correct");

        check(last_packet[3] == dut.remaining_time,
              "Packet remaining time is correct");

        check(last_packet[4] == 0,
              "Packet event time is zero");

        check(last_packet[5] == `NO_WINNER,
              "Packet winner is correct");

        $display(
            "Received packet: %h %h %h %h %h %h",
            last_packet[0],
            last_packet[1],
            last_packet[2],
            last_packet[3],
            last_packet[4],
            last_packet[5]
        );

        // TC19：UART 模式下紅隊獲勝
        $display("\nTC19: UART Red Team Wins");

        for (i = 0; i < 95; i = i + 1)
            send_uart(`CMD_RED);

        wait_cycles(10);

        check(dut.position == 0,
              "UART reaches red boundary");

        check(dut.winner == `RED_WIN,
              "UART red team wins");

        check(dut.state == `RESULT,
              "UART game enters RESULT");

        // 驗證獲勝後的 UART 封包
        wait_packets(2);

        check(last_packet[1] == 0,
              "Result packet position is zero");

        check(last_packet[2] == `RESULT,
              "Result packet state is RESULT");

        check(last_packet[5] == `RED_WIN,
              "Result packet winner is RED");

        // TC20：UART Restart
        $display("\nTC20: UART Restart");

        send_uart(`CMD_RESTART);

        check(dut.state == `IDLE,
              "UART restart returns to IDLE");

        send_uart(`CMD_START);

        check(dut.state == `NORMAL,
              "UART starts a new game");

        check(dut.position == 100,
              "UART new game resets position");

        check(dut.winner == `NO_WINNER,
              "UART new game clears winner");

        // TC21：遊戲途中 Reset
        $display("\nTC21: Reset During Game");

        send_uart(`CMD_BLUE);
        send_uart(`CMD_BLUE);

        check(dut.position == 102,
              "Position changed before reset");

        reset_system;

        check(dut.state == `IDLE,
              "Reset returns to IDLE");

        check(dut.position == 100,
              "Reset restores center position");

        check(dut.winner == `NO_WINNER,
              "Reset clears winner");

        check(dut.game_active == 0,
              "Reset disables game");

        check(LEDR == 10'b0000000000,
              "Reset turns off LEDs");

        check(
            {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0}
            == 48'hFFFFFFFFFFFF,
            "Reset turns off seven segments"
        );

        // 解除對隨機事件的控制
        release dut.random_event;

        // 印出最終測試結果
        $display("\n================================");
        $display("Integration Test Summary");
        $display("================================");
        $display("Total checks : %0d",
                 pass_count + fail_count);
        $display("Passed       : %0d", pass_count);
        $display("Failed       : %0d", fail_count);

        if (fail_count == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("================================");

        $finish;
    end

    // 全域模擬時間上限
    // 避免程式因為意外狀況無限執行
    initial begin
        #(CLK_PERIOD * CLK_FREQ * 300);

        $display("[FAIL] Global simulation timeout");
        $finish;
    end

endmodule