`timescale 1ns / 1ps
module tb_reset_check;
    reg clk = 0; always #5 clk = ~clk; 
    reg rst_n = 0;
    reg clk_1mhz = 0;
    reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin counter <= 0; clk_1mhz <= ~clk_1mhz; end
        else counter <= counter + 1;
    end
    reg mode_sel = 0;
    wire [15:0] dac_data; wire dac_valid; wire [31:0] dbg_phase_acc;
    
    waveform_lut lut (.clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel),
        .lfm_start_inc(32'hAAAA_AAAA), .lfm_step(32'h0000_1111), .lfm_duration(32'd1000),
        .dac_data(dac_data), .dac_valid(dac_valid), .dbg_phase_acc(dbg_phase_acc)
    );
    
    initial begin
        #33 rst_n = 1;
        #10500;
        $display("Time: %0d ns | Phase Acc BEFORE transition: %0h", $time, dbg_phase_acc);
        @(posedge clk);
        mode_sel = 1;
        $display("Time: %0d ns | mode_sel forced to 1. Phase Acc: %0h", $time, dbg_phase_acc);
        @(posedge clk);
        $display("Time: %0d ns | 1 clock later. Phase Acc: %0h", $time, dbg_phase_acc);
        @(posedge clk);
        $display("Time: %0d ns | 2 clocks later. Phase Acc: %0h", $time, dbg_phase_acc);
        $finish;
    end
endmodule
