`timescale 1ns / 1ps
module tb_clock_check2;
    reg clk = 0; always #5 clk = ~clk; 
    reg rst_n = 0;
    reg clk_1mhz = 0;
    reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin counter <= 0; clk_1mhz <= ~clk_1mhz; end
        else counter <= counter + 1;
    end
    
    reg mode_sel = 1;
    wire [15:0] dac_data; wire dac_valid; wire [31:0] dbg_phase_acc;
    
    waveform_lut lut (.clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel),
        .lfm_start_inc(32'd85899346), .lfm_step(32'd85899), .lfm_duration(32'd1000),
        .dac_data(dac_data), .dac_valid(dac_valid), .dbg_phase_acc(dbg_phase_acc)
    );
    
    initial begin
        rst_n = 0;
        #33 rst_n = 1;
        #1000;
        @(posedge clk);
        mode_sel = 0; // Trigger reset and seed freq_acc
        
        #1050; // wait for 1mhz tick
        $display("Time: %0d ns | Phase Acc: %0d", $time, dbg_phase_acc);
        #1000;
        $display("Time: %0d ns | Phase Acc: %0d (Diff: %0d, expected %0d)", $time, dbg_phase_acc, dbg_phase_acc - 0, 32'd85899346);
        #10;
        $display("Time: %0d ns | Phase Acc 10ns later: %0d", $time, dbg_phase_acc);
        $finish;
    end
endmodule
