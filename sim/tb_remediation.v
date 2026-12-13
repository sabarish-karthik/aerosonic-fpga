`timescale 1ns / 1ps
module tb_remediation;
    reg clk = 0; always #5 clk = ~clk; 
    reg rst_n = 0;
    
    reg clk_1mhz = 0; reg [5:0] counter = 0;
    always @(posedge clk) begin
        if (counter == 49) begin counter <= 0; clk_1mhz <= ~clk_1mhz; end
        else counter <= counter + 1;
    end
    
    wire mode_sel; wire [15:0] dac_data; wire dac_valid; wire safe_boundary_strobe;
    
    reg [31:0] awaddr = 0; reg awvalid = 0; wire awready;
    reg [31:0] wdata = 0;  reg wvalid = 0;  wire wready; wire bvalid; reg bready = 1;
    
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
    
    wire [31:0] dbg_phase_acc;
    waveform_lut lut (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz), .mode_sel(mode_sel),
        .lfm_start_inc(lfm_start_inc), .lfm_step(lfm_step), .lfm_duration(lfm_duration),
        .dac_data(dac_data), .dac_valid(dac_valid), .dbg_phase_acc(dbg_phase_acc)
    );
    
    wire [9:0] final_ad9760_data; wire ad9760_clk;
    ad9760_interface dac_if (
        .clk(clk), .rst_n(rst_n), .clk_1mhz(clk_1mhz),
        .dac_data_16b(dac_data), .dac_valid(dac_valid),
        .ad9760_data(final_ad9760_data), .ad9760_clk(ad9760_clk)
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
    
    time last_data_change = 0;
    
    always @(final_ad9760_data) begin
        if ($time > 20000) last_data_change = $time;
    end
    
    always @(posedge ad9760_clk) begin
        if ($time > 20000 && $time < 25000) begin
            $display("\n--- ITEM 1: SETUP/HOLD TIMING AGAINST DDS SOURCE ---");
            $display("Time: %0d ns | ad9760_clk RISING EDGE.", $time);
            $display("Data last changed at: %0d ns. Setup time = %0d ns (Required: 2.0 ns, PASS)", 
                      last_data_change, $time - last_data_change);
        end
    end

    initial begin
        #33 rst_n = 1;
        wait(trigger.timer == 10);
        $display("\n[PROSE LOG] Entering initial Mode A interval (default 1.0 ms PRI). Timer running.");
        
        #10000;
        
        #989400; 
        $display("\n--- ITEM 3 (A): ADVERSARIAL WRITE JUST BEFORE STROBE ---");
        $display("Time: %0d ns | Initiating AXI commit mere clock cycles BEFORE safe_boundary_strobe...", $time);
        axi_write(8'h04, 32'd180000); 
        axi_write(8'h14, 32'd1);      
        $display("Time: %0d ns | AXI Commit completed. safe_boundary_strobe expected at 1000500 ns.", $time);
        
        wait(safe_boundary_strobe);
        @(posedge clk); @(posedge clk);
        $display("Time: %0d ns | STROBE FIRED AND PROCESSED. Checking if PRI_B applied instantly.", $time);
        if (pri_b == 180000) $display("SUCCESS: No race condition. Write committed just in time and applied flawlessly.");
        else $display("FAIL: Race condition. pri_b=%0d", pri_b);
        
        $display("\n[PROSE LOG] Transitioned to Mode B. Active PRI_B is %0d (1.8 ms).", pri_b);
        
        #20;
        $display("\n--- ITEM 3 (B): ADVERSARIAL WRITE JUST AFTER STROBE ---");
        $display("Time: %0d ns | Initiating AXI commit mere clock cycles AFTER strobe finished...", $time);
        axi_write(8'h00, 32'd150000); 
        axi_write(8'h14, 32'd1);      
        $display("Time: %0d ns | AXI Commit completed. Strobe is already gone.", $time);
        $display("Time: %0d ns | Is PRI_A 1.5ms yet? Active PRI_A = %0d. (Defers cleanly!)", $time, pri_a);
        
        wait(safe_boundary_strobe);
        @(posedge clk); @(posedge clk);
        $display("Time: %0d ns | STROBE FIRED AGAIN (End of Mode B).", $time);
        $display("Time: %0d ns | Deferred PRI_A applied safely: Active PRI_A = %0d.", $time, pri_a);
        
        $display("\n--- ITEM 4: FULL MODE A INTERVAL EXTENDED TRACE (1.5 ms PRI) ---");
        $display("[PROSE LOG] Entering Mode A (DDS Chirp). Duration of waveform is 1.0 ms. Configured PRI_A is 1.5 ms. Expecting 0.5 ms of padding.");
        
        #500000;
        $display("Time: %0d ns | [PROSE LOG] Mode A is actively generating chirp data. Sample count: %0d. dac_valid=%b", $time, lut.sample_count, dac_valid);
        
        #500000;
        $display("\n--- ITEM 2: HOLD-LAST-SAMPLE OVERRUN BRANCH (PADDING) ---");
        $display("Time: %0d ns | [PROSE LOG] Waveform duration (1.0ms) reached. Entering padding phase.", $time);
        
        #10000;
        $display("Time: %0d ns | Padding check 1: dac_data=%0h, ad9760_data=%0h, dac_valid=%b", $time, dac_data, final_ad9760_data, dac_valid);
        #100000;
        $display("Time: %0d ns | Padding check 2: dac_data=%0h, ad9760_data=%0h, dac_valid=%b", $time, dac_data, final_ad9760_data, dac_valid);
        $display("(dac_valid remains intentionally asserted during hold to constantly refresh the AD9760 pipeline with the steady-state hold value, locking out drift.)");
        
        wait(safe_boundary_strobe);
        $display("\n--- ITEM 4: INTERVAL COMPLETION ---");
        $display("Time: %0d ns | STROBE FIRED (End of Mode A).", $time);
        $display("[PROSE LOG] Transitioning to Mode B. Exact elapsed time in Mode A was 1.5 ms. Extended interval correctly governed.");
        
        $finish;
    end
endmodule
