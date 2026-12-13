`timescale 1ns / 1ps

module waveform_lut_v2 (
    input wire clk,
    input wire rst_n,
    input wire clk_1mhz,
    input wire mode_sel,
    input wire [31:0] lfm_start_inc,
    input wire [31:0] lfm_step,
    input wire [31:0] lfm_duration,
    input wire [15:0] digital_gain,
    
    input wire [31:0] carrier_inc,
    input wire [31:0] chip_rate_inc,
    input wire [31:0] mode_b_duration,
    
    // LUT Write interface from AXI
    input wire lut_we,
    input wire [10:0] lut_addr,
    input wire [15:0] lut_wdata,
    input wire bank_toggle_strobe,
    
    output reg [15:0] dac_data,
    output reg dac_valid,
    output wire [31:0] dbg_phase_acc
);

    (* rom_style = "block" *) reg [15:0] sine_lut [0:1023];
    
    // Double buffered ping-pong BRAM (4096 deep)
    (* rom_style = "block" *) reg [15:0] preemph_lut [0:4095];
    
    // 13-bit Barker Sequence
    wire [0:12] barker_seq = 13'b1111100110101;
    
    reg bank_read = 0;
    wire bank_write = ~bank_read;

    initial begin
        $readmemh("sine_lut.mem", sine_lut);
    end
    
    reg clk_1mhz_d;
    always @(posedge clk) begin
        if (!rst_n) clk_1mhz_d <= 0;
        else clk_1mhz_d <= clk_1mhz;
    end
    
    wire en_1mhz = clk_1mhz & ~clk_1mhz_d;
    
    reg [31:0] phase_acc;
    reg [31:0] freq_acc;
    reg [31:0] sample_count;
    
    reg [31:0] chip_timer_acc;
    reg [3:0] chip_index;
    
    reg mode_sel_d;
    
    reg [15:0] raw_sample;
    reg [15:0] gain_val;
    reg raw_valid;
    reg barker_bit_pipe;
    
    wire [32:0] next_chip_timer = chip_timer_acc + chip_rate_inc;
    
    always @(posedge clk) begin
        if (!rst_n) begin
            phase_acc <= 0;
            freq_acc <= 0;
            sample_count <= 0;
            chip_timer_acc <= 0;
            chip_index <= 0;
            mode_sel_d <= 0;
            raw_valid <= 0;
            raw_sample <= 0;
            gain_val <= 0;
            bank_read <= 0;
            barker_bit_pipe <= 1;
        end else begin
            if (bank_toggle_strobe) begin
                bank_read <= ~bank_read;
            end
            
            if (lut_we) begin
                preemph_lut[{bank_write, lut_addr}] <= lut_wdata;
            end
            
            raw_valid <= 0;
            if (en_1mhz) begin
                if (mode_sel == mode_sel_d) begin
                    if (mode_sel == 0) begin
                        if (sample_count < lfm_duration) begin
                            raw_sample <= sine_lut[phase_acc[31:22]];
                            gain_val <= preemph_lut[{bank_read, sample_count[10:0]}];
                            barker_bit_pipe <= 1;
                            
                            phase_acc <= phase_acc + freq_acc;
                            freq_acc <= freq_acc + lfm_step;
                            sample_count <= sample_count + 1;
                        end else begin
                            raw_sample <= raw_sample;
                            gain_val <= gain_val;
                        end
                    end else begin
                        if (chip_index < 13) begin
                            raw_sample <= sine_lut[phase_acc[31:22]];
                            gain_val <= digital_gain;
                            barker_bit_pipe <= barker_seq[chip_index];
                            
                            phase_acc <= phase_acc + carrier_inc;
                            chip_timer_acc <= next_chip_timer[31:0];
                            if (next_chip_timer[32]) begin
                                chip_index <= chip_index + 1;
                            end
                        end else begin
                            raw_sample <= raw_sample;
                            gain_val <= gain_val;
                        end
                    end
                end else begin
                    mode_sel_d <= mode_sel;
                    if (mode_sel != mode_sel_d) begin
                        if (mode_sel == 0) begin
                            phase_acc <= 0;
                            freq_acc <= lfm_start_inc;
                            sample_count <= 0;
                        end else begin
                            phase_acc <= 0;
                            chip_timer_acc <= 0;
                            chip_index <= 0;
                        end
                    end
                end
                raw_valid <= 1;
            end
        end
    end
    
    // Stage 2: Multiply and Phase Flip
    wire signed [15:0] actual_raw = (mode_sel_d == 1 && barker_bit_pipe == 0) ? (~raw_sample + 1) : raw_sample;
    wire signed [15:0] signed_gain = gain_val;
    
    always @(posedge clk) begin
        if (!rst_n) begin
            dac_data <= 0;
            dac_valid <= 0;
        end else if (raw_valid) begin
            dac_data <= (actual_raw * signed_gain) >>> 15;
            dac_valid <= 1;
        end else begin
            dac_valid <= 0;
        end
    end
    
    assign dbg_phase_acc = phase_acc;

endmodule
