`timescale 1ns / 1ps

module clk_div_100 (
    input  wire clk_100mhz,
    input  wire rst_n,
    output reg  clk_1mhz
);

    // To divide 100MHz down to 1MHz with a 50% duty cycle, 
    // we toggle the output every 50 clock cycles.
    // 0 to 49 represents 50 states.
    reg [5:0] counter;

    always @(posedge clk_100mhz or negedge rst_n) begin
        if (!rst_n) begin
            counter  <= 6'd0;
            clk_1mhz <= 1'b0;
        end else begin
            if (counter == 6'd49) begin
                counter  <= 6'd0;
                clk_1mhz <= ~clk_1mhz;
            end else begin
                counter  <= counter + 1'b1;
            end
        end
    end

endmodule
