`timescale 1ns / 1ps
module tb_mode_switch;
    reg clk = 0;
    always #5 clk = ~clk; // 100MHz, 10ns period
    
    reg rst_n = 0;
    reg clk_1mhz = 0;
    
    reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin
            counter <= 0;
            clk_1mhz <= ~clk_1mhz;
        end else begin
            counter <= counter + 1;
        end
    end
    
    wire mode_sel;
    wire [15:0] dac_data;
    wire dac_valid;
    
    // Using full actual values: A = 100k, B = 130k
    mode_trigger_fsm #(
        .THRESHOLD_A(100000), 
        .THRESHOLD_B(130000)
    ) trigger (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel)
    );
    
    waveform_lut lut (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel),
        .dac_data(dac_data), .dac_valid(dac_valid)
    );
    
    integer switch_time = 0;
    integer current_time_ns = 0;
    reg last_mode = 0;
    reg pending_switch = 0;
    
    initial begin
        #33 rst_n = 1;
        #6000000; // run for 6 ms
        $display("SIMULATION COMPLETE");
        $finish;
    end
    
    always @(posedge clk) begin
        current_time_ns = $time;
        
        if (mode_sel != last_mode) begin
            switch_time = current_time_ns;
            $display("Time: %0d ns | Mode switched from %b to %b!", current_time_ns, last_mode, mode_sel);
            last_mode = mode_sel;
            pending_switch = 1;
        end
        
        if (dac_valid && pending_switch) begin
            $display("Time: %0d ns | FIRST dac_valid after switch!", current_time_ns);
            $display("LATENCY MEASUREMENT: %0d ns (%0d clk cycles at 100MHz)", 
                     current_time_ns - switch_time, (current_time_ns - switch_time)/10);
            pending_switch = 0;
        end
    end
endmodule
