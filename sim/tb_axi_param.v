`timescale 1ns / 1ps
module tb_axi_param;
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
    wire safe_boundary_strobe;
    
    // AXI wires
    reg [31:0] awaddr = 0;
    reg awvalid = 0;
    wire awready;
    reg [31:0] wdata = 0;
    reg wvalid = 0;
    wire wready;
    wire bvalid;
    reg bready = 1;
    
    // Parameter wires
    wire [31:0] pri_a, pri_b, lfm_start_inc, lfm_step, lfm_duration;
    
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
    
    waveform_lut lut (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel),
        .lfm_start_inc(lfm_start_inc), .lfm_step(lfm_step), .lfm_duration(lfm_duration),
        .dac_data(dac_data), .dac_valid(dac_valid)
    );
    
    task axi_write(input [31:0] addr, input [31:0] data);
    begin
        @(posedge clk);
        awaddr = addr; awvalid = 1;
        wdata = data; wvalid = 1;
        wait(awready && wready);
        @(posedge clk);
        awvalid = 0; wvalid = 0;
        wait(bvalid);
    end
    endtask
    
    integer switch_time = 0;
    integer current_time_ns = 0;
    reg last_mode = 0;
    
    initial begin
        #33 rst_n = 1;
        
        // Wait for Mode 0 to start
        #15000;
        
        // ADVERSARIAL WRITE MID-PULSE
        $display("Time: %0d ns | Initiating adversarial mid-pulse AXI write...", $time);
        axi_write(8'h00, 32'd150000); // Change PRI A to 1.5ms
        axi_write(8'h04, 32'd180000); // Change PRI B to 1.8ms
        axi_write(8'h14, 32'd1);      // COMMIT
        $display("Time: %0d ns | AXI Write complete. Shadows updated. Active parameters: PRI_A=%0d", $time, pri_a);
        
        #3000000;
        $display("SIMULATION COMPLETE");
        $finish;
    end
    
    always @(posedge clk) begin
        current_time_ns = $time;
        if (mode_sel != last_mode) begin
            switch_time = current_time_ns;
            $display("Time: %0d ns | Mode switched from %b to %b! Active PRI_A=%0d, PRI_B=%0d", 
                     current_time_ns, last_mode, mode_sel, pri_a, pri_b);
            last_mode = mode_sel;
        end
    end
endmodule
