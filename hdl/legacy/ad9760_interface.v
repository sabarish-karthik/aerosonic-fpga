`timescale 1ns / 1ps

module ad9760_interface_v2 (
    input  wire        clk,          // 100 MHz fabric clock
    input  wire        rst_n,        // Active-low reset
    input  wire        clk_1mhz,     // 1 MHz divided clock (DAC Clock)
    
    input  wire [15:0] dac_data_16b, // 16-bit signed sample from LUT
    input  wire        dac_valid,    // High for 1 clock cycle when new data is ready
    
    output wire [9:0]  ad9760_data,  // 10-bit physical DAC data
    output wire        ad9760_clk    // Physical DAC clock
);

    wire [9:0] dac_10b_raw = {~dac_data_16b[15], dac_data_16b[14:6]};
    
    // Register the data strictly when dac_valid is asserted by the upstream LUT/DSP.
    // This respects the AXI-style valid handshake rather than blindly assuming
    // data is always available on a fixed phase of the 1MHz clock.
    reg [9:0] data_out_reg;
    always @(posedge clk) begin
        if (!rst_n) begin
            data_out_reg <= 10'd512; // Midscale offset
        end else if (dac_valid) begin
            data_out_reg <= dac_10b_raw;
        end
    end
    
    assign ad9760_data = data_out_reg;
    assign ad9760_clk = clk_1mhz;

endmodule
