`timescale 1ns / 1ps

module mode_trigger_fsm_v2 (
    input  wire clk,
    input  wire rst_n,
    input  wire clk_1mhz,
    
    // AXI parameters (safe committed)
    input  wire [31:0] pri_a,
    input  wire [31:0] pri_b,
    input  wire target_mode,
    
    // Safe boundary strobe (triggers commit in AXI register block)
    output wire safe_boundary_strobe,
    
    output reg  mode_sel
);

    reg clk_1mhz_d;
    always @(posedge clk) begin
        if (!rst_n) clk_1mhz_d <= 1'b0;
        else clk_1mhz_d <= clk_1mhz;
    end
    
    wire falling_edge = ~clk_1mhz & clk_1mhz_d;

    reg [31:0] timer;
    reg trigger_pending;
    
    wire [31:0] current_threshold = (mode_sel == 1'b0) ? pri_a : pri_b;
    
    // Strobe is high exactly when we switch modes and reset things safely
    assign safe_boundary_strobe = falling_edge & trigger_pending;
    
    always @(posedge clk) begin
        if (!rst_n) begin
            timer <= 0;
            mode_sel <= 0;
            trigger_pending <= 0;
        end else begin
            if (timer >= current_threshold - 1) begin
                timer <= 0;
                trigger_pending <= 1'b1;
            end else begin
                timer <= timer + 1;
            end
            
            if (safe_boundary_strobe) begin
                mode_sel <= target_mode;
                trigger_pending <= 1'b0;
            end
        end
    end

endmodule
