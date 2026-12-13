`timescale 1ns / 1ps
module tb_ad9760_interface;
    reg clk = 0;
    always #5 clk = ~clk; // 100MHz
    
    reg rst_n = 0;
    reg clk_1mhz = 0;
    
    // Simulate the 1MHz divider from Stage 2
    reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin
            counter <= 0;
            clk_1mhz <= ~clk_1mhz;
        end else begin
            counter <= counter + 1;
        end
    end
    
    reg [15:0] dummy_data = 16'h0000;
    wire [9:0] ad9760_data;
    wire ad9760_clk;
    
    ad9760_interface uut (
        .clk(clk),
        .rst_n(rst_n),
        .clk_1mhz(clk_1mhz),
        .dac_data_16b(dummy_data),
        .ad9760_data(ad9760_data),
        .ad9760_clk(ad9760_clk)
    );
    
    time data_change_time = 0;
    
    initial begin
        #33 rst_n = 1;
        #3000; // run for a few us
        $display("SIMULATION COMPLETE");
        $finish;
    end
    
    // Vary the data slightly to force transitions
    always @(posedge clk_1mhz) dummy_data <= dummy_data + 16'h1000;
    
    always @(ad9760_data) begin
        if (rst_n) data_change_time = $time;
    end
    
    always @(posedge ad9760_clk) begin
        if (rst_n && data_change_time > 0) begin
            $display("Time: %0t ns | AD9760 CLK Rising (Latch) Edge. Data changed %0t ns ago (Setup Time)", 
                     $time, $time - data_change_time);
        end
    end
    
    always @(negedge ad9760_clk) begin
        if (rst_n && data_change_time > 0 && ($time - data_change_time < 500)) begin
            $display("Time: %0t ns | AD9760 CLK Falling Edge. Data held stable for %0t ns after Latch Edge (Hold Time)", 
                     $time, 500 - ($time - data_change_time));
        end
    end
endmodule
