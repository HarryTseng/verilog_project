`timescale 1ns/1ps

module tb_tick_generator;

    reg clk = 0;
    reg reset;

    wire tick_1s;

    integer errors = 0;
    integer cycle_count = 0;
    integer pulse_count = 0;

    reg previous_tick = 0;

    always #10 clk = ~clk;

    tick_generator #(
        .CLK_FREQ(10)
    ) uut (
        .clk(clk),
        .reset(reset),
        .tick_1s(tick_1s)
    );

    always @(posedge clk) begin

        #1;

        if (reset) begin
            cycle_count = 0;
            previous_tick = 0;

            if (tick_1s !== 0) begin
                errors = errors + 1;
                $display("FAIL: reset");
            end
        end
        else begin

            cycle_count = cycle_count + 1;

            // 每 10 個 Clock 應產生一次 Pulse
            if (tick_1s !==
                ((cycle_count % 10) == 0)) begin

                errors = errors + 1;
                $display("FAIL: cycle=%d tick=%b",
                         cycle_count, tick_1s);

            end

            // Pulse 不可維持超過一個 Clock
            if (tick_1s && previous_tick) begin
                errors = errors + 1;
                $display("FAIL: pulse too long");
            end

            if (tick_1s) begin
                pulse_count = pulse_count + 1;
                $display("PASS: pulse at cycle %d",
                         cycle_count);
            end

            previous_tick = tick_1s;

        end
    end

    initial begin

        $dumpfile("tb_tick_generator.vcd");
        $dumpvars(0, tb_tick_generator);

        reset = 1;

        repeat (2) @(negedge clk);
        reset = 0;

        // 執行 35 個 Clock，應產生三次 Pulse
        repeat (35) @(negedge clk);

        if (pulse_count != 3) begin
            errors = errors + 1;
            $display("FAIL: pulse count");
        end

        // 計數途中 Reset
        reset = 1;

        repeat (2) @(negedge clk);
        reset = 0;

        // Reset 後重新計數
        repeat (10) @(negedge clk);

        if (pulse_count != 4) begin
            errors = errors + 1;
            $display("FAIL: restart counting");
        end

        $display("Total errors: %d", errors);
        $finish;
    end

endmodule