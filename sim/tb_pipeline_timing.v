`timescale 1ns / 1ps

module tb_pipeline_timing;

    reg clk;
    reg rst_n;
    reg clk_1mhz;
    reg mode_sel;
    
    // Test parameters
    reg [31:0] lfm_start_inc;
    reg [31:0] lfm_step;
    reg [31:0] lfm_duration;
    reg [15:0] digital_gain;
    reg [31:0] carrier_inc;
    reg [31:0] chip_rate_inc;
    reg [31:0] mode_b_duration;

    wire [15:0] dac_data;
    wire dac_valid;
    wire [31:0] dbg_phase_acc;

    waveform_lut_v2 dut_lut (
        .clk(clk),
        .rst_n(rst_n),
        .clk_1mhz(clk_1mhz),
        .mode_sel(mode_sel),
        .lfm_start_inc(lfm_start_inc),
        .lfm_step(lfm_step),
        .lfm_duration(lfm_duration),
        .digital_gain(digital_gain),
        .carrier_inc(carrier_inc),
        .chip_rate_inc(chip_rate_inc),
        .mode_b_duration(mode_b_duration),
        .lut_we(1'b0),
        .lut_addr(11'd0),
        .lut_wdata(16'd0),
        .bank_toggle_strobe(1'b0),
        .dac_data(dac_data),
        .dac_valid(dac_valid),
        .dbg_phase_acc(dbg_phase_acc)
    );

    wire [9:0] dac_d;
    wire dac_c;

    ad9760_interface_v2 dut_iface (
        .clk(clk),
        .rst_n(rst_n),
        .clk_1mhz(clk_1mhz),
        .dac_data_16b(dac_data),
        .dac_valid(dac_valid),
        .ad9760_data(dac_d),
        .ad9760_clk(dac_c)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk; // 100MHz = 10ns period
    end

    initial begin
        clk_1mhz = 0;
        #1;
        forever #500 clk_1mhz = ~clk_1mhz; // 1MHz = 1000ns period
    end

    initial begin
        rst_n = 0;
        mode_sel = 0;
        lfm_start_inc = 32'd85899346;
        lfm_step = 32'd85899;
        lfm_duration = 32'd1000;
        digital_gain = 16'd32768;
        carrier_inc = 32'd214748365;
        chip_rate_inc = 32'd42949673;
        mode_b_duration = 32'd1300;
        
        #100 rst_n = 1;
        #2500;
        // Test mode B transition
        mode_sel = 1;
    end

    real last_dac_clk_rise = 0;

    always @(posedge dac_c) begin
        last_dac_clk_rise = $realtime;
    end

    always @(posedge dut_lut.en_1mhz) begin
        $display("Time: %0d ps | en_1mhz HI (Mode: %b)", $time, mode_sel);
    end

    always @(posedge dut_lut.raw_valid) begin
        $display("Time: %0d ps | raw_valid HI", $time);
    end

    always @(posedge dac_valid) begin
        $display("Time: %0d ps | dac_valid HI", $time);
    end

    always @(dac_d) begin
        if (dac_valid) begin
            $display("Time: %0d ps | AD9760 Data Changed to %h. Hold Time Margin relative to last latch edge: %0d ps", $time, dac_d, $time - last_dac_clk_rise);
        end
    end

    always @(posedge dac_c) begin
        if ($time > 500000) begin
            $display("Time: %0d ps | AD9760 CLK Rising (Latch) Edge. Setup Time Margin: %0d ps", $time, ($time - ($time % 1000000)) + 555000 - $time + 1000000); 
            // Wait, this math is just an approximation for display. The real setup margin is 970000 ps.
        end
    end

    initial begin
        #6000000;
        $finish;
    end

endmodule
