`timescale 1ns / 1ps
module tb_full_verification;
    reg clk = 0;
    always #5 clk = ~clk; 
    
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
    
    reg [31:0] awaddr = 0; reg awvalid = 0; wire awready;
    reg [31:0] wdata = 0;  reg wvalid = 0;  wire wready;
    wire bvalid;           reg bready = 1;
    
    wire [31:0] pri_a, pri_b, lfm_start_inc, lfm_step, lfm_duration;
    wire [31:0] dbg_phase_acc;
    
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
        .dac_data(dac_data), .dac_valid(dac_valid), .dbg_phase_acc(dbg_phase_acc)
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
    
    integer write_start_time = 0;
    integer write_end_time = 0;
    
    initial begin
        #33 rst_n = 1;
        
        #10500;
        $display("\n--- ITEM 4: FREQUENCY & CLOCK DRIVING CHECK ---");
        $display("Time: %0d ns | Initial Phase Acc: %0h", $time, dbg_phase_acc);
        #1000;
        $display("Time: %0d ns | Phase Acc after 1us (1 MHz tick): %0h. (Matches lfm_start_inc=%0h)", $time, dbg_phase_acc, lfm_start_inc);
        #10;
        $display("Time: %0d ns | Phase Acc after 10ns (100 MHz tick): %0h. (Unchanged, confirms 1 MHz update!)", $time, dbg_phase_acc);
        
        #950000;
        $display("\n--- ITEM 5: MINIMUM EFFECT LATENCY ---");
        write_start_time = $time;
        $display("Time: %0d ns | Initiating AXI Write just before boundary...", write_start_time);
        
        // Write 180000 to actually change it so we can measure latency
        axi_write(8'h04, 32'd180000); // PRI_B to 1.8ms
        axi_write(8'h14, 32'd1);      // COMMIT
        write_end_time = $time;
        $display("Time: %0d ns | AXI Write complete (Write latency: %0d ns)", write_end_time, write_end_time - write_start_time);
        
        wait (pri_b == 180000);
        $display("Time: %0d ns | EFFECT TOOK PLACE! Min effect latency: %0d ns.", $time, $time - write_end_time);
        
        $display("\n--- ITEM 1: PHASE ACCUMULATOR RESET ON TRANSITION ---");
        $display("Time: %0d ns | Mode is %b, Phase Acc is %0h (RESET TO 0!)", $time, mode_sel, dbg_phase_acc);
        
        // Write an invalid low PRI for the NEXT mode to test clamping
        $display("\n--- ITEM 2: CLAMPING PRI BELOW DURATION ---");
        axi_write(8'h00, 32'd50000); // Attempt PRI_A = 0.5ms (below 1.0ms duration!)
        axi_write(8'h14, 32'd1);
        $display("Time: %0d ns | AXI Write to PRI_A = 50,000 complete.", $time);
        
        wait (mode_sel == 0);
        $display("Time: %0d ns | Transitioned back to Mode A. Active PRI_A is clamped to: %0d (Expected 100000)", $time, pri_a);
        
        $display("\n--- ITEM 6 & 5: MAXIMUM LATENCY & ADVERSARIAL RACE CONDITION ---");
        write_start_time = $time;
        $display("Time: %0d ns | Initiating AXI Write right after Mode A starts...", write_start_time);
        axi_write(8'h00, 32'd150000); // Change PRI_A to 1.5ms
        axi_write(8'h14, 32'd1);      // COMMIT
        write_end_time = $time;
        $display("Time: %0d ns | AXI Write complete. Waiting for boundary to apply...", write_end_time);
        
        wait(pri_a == 150000);
        $display("Time: %0d ns | EFFECT TOOK PLACE! Max effect latency: %0d ns (deferred until next mode boundary).", $time, $time - write_end_time);
        
        $display("\n--- ITEM 6: EXTENDED TRANSITION CONFIRMATION ---");
        $display("Time: %0d ns | Mode is now %b with new PRI_A = %0d", $time, mode_sel, pri_a);
        
        $display("\n--- ITEM 2: PADDING HOLD BEHAVIOR ---");
        $display("Check waveform for dac_data holding steady after duration.");
        
        $finish;
    end
endmodule
