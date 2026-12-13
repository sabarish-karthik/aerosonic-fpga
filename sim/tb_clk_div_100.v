`timescale 1ns / 1ps

module tb_clk_div_100;
    reg clk_100mhz;
    reg rst_n;
    wire clk_1mhz;

    clk_div_100 uut (
        .clk_100mhz(clk_100mhz),
        .rst_n(rst_n),
        .clk_1mhz(clk_1mhz)
    );

    // Generate 100MHz clock: 10ns period -> toggle every 5ns
    initial begin
        clk_100mhz = 0;
        forever #5 clk_100mhz = ~clk_100mhz;
    end

    time last_edge_time;
    time current_period;
    time high_time_start;

    initial begin
        rst_n = 0;
        #27; // Reset de-asserts asynchronously relative to clock
        rst_n = 1;
        
        last_edge_time = 0;
        high_time_start = 0;

        #10000; // run for 10us (10 periods of 1MHz)
        $display("SIMULATION COMPLETE");
        $finish;
    end

    // Measure period on rising edges
    always @(posedge clk_1mhz) begin
        if (last_edge_time > 0) begin
            current_period = $time - last_edge_time;
            $display("Time: %0t ns | 1MHz Clock Rising Edge! Measured Period: %0t ns (Target: 1000 ns)", $time, current_period);
            if (current_period != 1000) begin
                $display("ERROR: Period is not 1000ns!");
            end
        end else begin
            $display("Time: %0t ns | 1MHz Clock First Rising Edge!", $time);
        end
        last_edge_time = $time;
        high_time_start = $time;
    end

    // Measure duty cycle (high time) on falling edges
    always @(negedge clk_1mhz) begin
        if (high_time_start > 0) begin
            $display("Time: %0t ns | 1MHz Clock Falling Edge! High Time: %0t ns (Target: 500 ns)", $time, $time - high_time_start);
        end
    end

endmodule
