`timescale 1ns/1ps

module tb_button_controller;

    reg clk = 0;
    reg reset;
    reg [1:0] key_n;

    wire red_click;
    wire blue_click;

    integer errors = 0;
    integer red_count = 0;
    integer blue_count = 0;

    reg previous_red = 0;
    reg previous_blue = 0;

    always #10 clk = ~clk;

    // 將去彈跳時間縮短為五個 Clock
    button_controller #(
        .DEBOUNCE_CYCLES(5)
    ) uut (
        .clk(clk),
        .reset(reset),
        .key_n(key_n),
        .red_click(red_click),
        .blue_click(blue_click)
    );

    // 記錄兩隊收到的點擊次數
    always @(posedge clk) begin

        #1;

        if (reset) begin
            previous_red = 0;
            previous_blue = 0;
        end
        else begin

            if (red_click)
                red_count = red_count + 1;

            if (blue_click)
                blue_count = blue_count + 1;

            // 確認點擊訊號只有一個 Clock
            if ((red_click && previous_red) ||
                (blue_click && previous_blue)) begin

                errors = errors + 1;
                $display("FAIL: pulse too long");

            end

            previous_red = red_click;
            previous_blue = blue_click;

        end
    end

    // 等待指定數量的 Clock
    task wait_cycles;
        input integer cycles;
        begin
            repeat (cycles) @(negedge clk);
        end
    endtask

    // 檢查累積點擊次數
    task check_count;
        input integer expected_red;
        input integer expected_blue;
        begin

            if (red_count != expected_red ||
                blue_count != expected_blue) begin

                errors = errors + 1;
                $display("FAIL: red=%d blue=%d",
                         red_count, blue_count);

            end
            else
                $display("PASS: red=%d blue=%d",
                         red_count, blue_count);

        end
    endtask

    initial begin

        $dumpfile("tb_button_controller.vcd");
        $dumpvars(0, tb_button_controller);

        reset = 1;
        key_n = 2'b11;

        wait_cycles(3);
        reset = 0;

        // 沒有按下按鈕
        wait_cycles(10);
        check_count(0, 0);

        // 模擬紅隊按鈕抖動
        key_n[0] = 0;
        wait_cycles(1);

        key_n[0] = 1;
        wait_cycles(1);

        key_n[0] = 0;
        wait_cycles(2);

        key_n[0] = 1;
        wait_cycles(10);

        // 抖動不應算成點擊
        check_count(0, 0);

        // 紅隊正常按下
        key_n[0] = 0;
        wait_cycles(15);
        check_count(1, 0);

        // 持續按住，不可重複計數
        wait_cycles(30);
        check_count(1, 0);

        // 放開不應產生點擊
        key_n[0] = 1;
        wait_cycles(15);
        check_count(1, 0);

        // 再次按下紅隊按鈕
        key_n[0] = 0;
        wait_cycles(15);
        check_count(2, 0);

        key_n[0] = 1;
        wait_cycles(15);

        // 藍隊按下
        key_n[1] = 0;
        wait_cycles(15);
        check_count(2, 1);

        key_n[1] = 1;
        wait_cycles(15);

        // 兩隊同時按下
        key_n = 2'b00;
        wait_cycles(15);
        check_count(3, 2);

        // 兩隊同時放開
        key_n = 2'b11;
        wait_cycles(15);
        check_count(3, 2);

        // Reset 測試
        reset = 1;
        #1;

        if (red_click !== 0 ||
            blue_click !== 0) begin

            errors = errors + 1;
            $display("FAIL: reset");

        end

        $display("Total errors: %d", errors);
        $finish;
    end

endmodule