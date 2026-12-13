`timescale 1ns / 1ps
module tb_debug;
    reg clk = 0; always #5 clk = ~clk; 
    reg rst_n = 0;
    
    reg clk_1mhz = 0; reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin counter <= 0; clk_1mhz <= ~clk_1mhz; end
        else counter <= counter + 1;
    end
    
    wire mode_sel; wire safe_boundary_strobe;
    wire [31:0] pri_a, pri_b, lfm_start_inc, lfm_step, lfm_duration;
    
    reg [31:0] awaddr = 0; reg awvalid = 0; wire awready;
    reg [31:0] wdata = 0;  reg wvalid = 0;  wire wready; wire bvalid; reg bready = 1;
    
    axi_param_ctrl axi_ctrl (
        .s_axi_aclk(clk), .s_axi_aresetn(rst_n),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(4'hf), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bvalid(bvalid), .s_axi_bready(bready),
        .safe_boundary_strobe(safe_boundary_strobe),
        .pri_a(pri_a), .pri_b(pri_b), .lfm_start_inc(lfm_start_inc),
        .lfm_step(lfm_step), .lfm_duration(lfm_duration)
    );
    
    mode_trigger_fsm trigger (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz),
        .pri_a(pri_a), .pri_b(pri_b),
        .safe_boundary_strobe(safe_boundary_strobe),
        .mode_sel(mode_sel)
    );
    
    task axi_write(input [31:0] addr, input [31:0] data);
    begin
        @(posedge clk);
        awaddr = addr; awvalid = 1; wdata = data; wvalid = 1;
        wait(awready && wready);
        @(posedge clk);
        awvalid = 0; wvalid = 0;
        wait(bvalid);
    end
    endtask
    
    initial begin
        #33 rst_n = 1;
        #989400; 
        axi_write(8'h04, 32'd180000); 
        axi_write(8'h14, 32'd1);      
        
        wait(safe_boundary_strobe);
        $display("Time: %0d ns | STROBE HIGH! pri_b=%0d", $time, pri_b);
        @(posedge clk);
        $display("Time: %0d ns | Next posedge! pri_b=%0d", $time, pri_b);
        @(posedge clk);
        $display("Time: %0d ns | Next posedge! pri_b=%0d", $time, pri_b);
        $finish;
    end
endmodule
