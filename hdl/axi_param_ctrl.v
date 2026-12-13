`timescale 1ns / 1ps

module axi_param_ctrl_v2 (
    input wire s_axi_aclk,
    input wire s_axi_aresetn,
    
    // AXI4-Lite Slave Interface
    input wire [31:0] s_axi_awaddr,
    input wire [2:0] s_axi_awprot,
    input wire s_axi_awvalid,
    output wire s_axi_awready,
    
    input wire [31:0] s_axi_wdata,
    input wire [3:0] s_axi_wstrb,
    input wire s_axi_wvalid,
    output wire s_axi_wready,
    
    output wire [1:0] s_axi_bresp,
    output wire s_axi_bvalid,
    input wire s_axi_bready,
    
    input wire [31:0] s_axi_araddr,
    input wire [2:0] s_axi_arprot,
    input wire s_axi_arvalid,
    output wire s_axi_arready,
    
    output wire [31:0] s_axi_rdata,
    output wire [1:0] s_axi_rresp,
    output wire s_axi_rvalid,
    input wire s_axi_rready,
    
    // Safety commit strobe from mode FSM
    input wire safe_boundary_strobe,
    
    // Active Parameters out to PL
    output reg [31:0] pri_a,
    output reg [31:0] pri_b,
    output reg [31:0] lfm_start_inc,
    output reg [31:0] lfm_step,
    output reg [31:0] lfm_duration,
    output reg [15:0] digital_gain,
    output reg [31:0] carrier_inc,
    output reg [31:0] chip_rate_inc,
    output reg [31:0] mode_b_duration,
    output reg target_mode,
    input wire active_mode,
    
    // LUT Write Interface to waveform_lut
    output reg lut_we,
    output reg [10:0] lut_addr,
    output reg [15:0] lut_wdata,
    output reg bank_toggle_strobe
);

    reg [31:0] shadow_pri_a = 100000;
    reg [31:0] shadow_pri_b = 130000;
    reg [31:0] shadow_lfm_start_inc = 32'd85899346;
    reg [31:0] shadow_lfm_step = 32'd257698;
    reg [31:0] shadow_lfm_duration = 32'd1000;
    reg [15:0] shadow_digital_gain = 16'd32768; 
    
    reg [31:0] shadow_carrier_inc = 32'd214748365;
    reg [31:0] shadow_chip_rate_inc = 32'd42949673;
    reg [31:0] shadow_mode_b_duration = 32'd1300;
    reg shadow_target_mode = 0;
    
    reg commit_req = 0;
    reg lut_commit_req = 0;
    
    // AXI state machine
    reg awready_reg, wready_reg, bvalid_reg, arready_reg, rvalid_reg;
    reg [31:0] rdata_reg;
    
    assign s_axi_awready = awready_reg;
    assign s_axi_wready  = wready_reg;
    assign s_axi_bresp   = 2'b00;
    assign s_axi_bvalid  = bvalid_reg;
    assign s_axi_arready = arready_reg;
    assign s_axi_rdata   = rdata_reg;
    assign s_axi_rresp   = 2'b00;
    assign s_axi_rvalid  = rvalid_reg;
    
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            awready_reg <= 0;
            wready_reg <= 0;
            bvalid_reg <= 0;
        end else begin
            if (~awready_reg && s_axi_awvalid && s_axi_wvalid) begin
                awready_reg <= 1;
                wready_reg <= 1;
            end else begin
                awready_reg <= 0;
                wready_reg <= 0;
            end
            
            if (awready_reg && wready_reg) begin
                bvalid_reg <= 1;
            end else if (bvalid_reg && s_axi_bready) begin
                bvalid_reg <= 0;
            end
        end
    end
    
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            commit_req <= 0;
            lut_commit_req <= 0;
            lut_we <= 0;
            lut_addr <= 0;
            lut_wdata <= 0;
            shadow_pri_a <= 100000;
            shadow_pri_b <= 130000;
            shadow_lfm_start_inc <= 32'd85899346;
            shadow_lfm_step <= 32'd257698;
            shadow_lfm_duration <= 32'd1000;
            shadow_digital_gain <= 16'd32768;
            shadow_carrier_inc <= 32'd214748365;
            shadow_chip_rate_inc <= 32'd42949673;
            shadow_mode_b_duration <= 32'd1300;
        end else begin
            lut_we <= 0;
            if (awready_reg && wready_reg) begin
                if (s_axi_awaddr[13]) begin // 0x2000 memory region
                    lut_we <= 1;
                    lut_addr <= s_axi_awaddr[12:2];
                    lut_wdata <= s_axi_wdata[15:0];
                end else begin
                    case (s_axi_awaddr[7:0])
                        8'h00: shadow_pri_a <= s_axi_wdata;
                        8'h04: shadow_pri_b <= s_axi_wdata;
                        8'h08: shadow_lfm_start_inc <= s_axi_wdata;
                        8'h0C: shadow_lfm_step <= s_axi_wdata;
                        8'h10: shadow_lfm_duration <= s_axi_wdata;
                        8'h14: begin
                            if (s_axi_wdata[0]) commit_req <= 1;
                            if (s_axi_wdata[1]) lut_commit_req <= 1;
                        end
                        8'h18: shadow_digital_gain <= s_axi_wdata[15:0];
                        8'h1C: shadow_carrier_inc <= s_axi_wdata;
                        8'h20: shadow_chip_rate_inc <= s_axi_wdata;
                        8'h24: shadow_mode_b_duration <= s_axi_wdata;
                        8'h28: shadow_target_mode <= s_axi_wdata[0];
                    endcase
                end
            end
            
            if (commit_req) begin
                commit_req <= 0;
            end
            if (lut_commit_req && safe_boundary_strobe) begin
                lut_commit_req <= 0;
            end
        end
    end

    wire [31:0] min_pri_a = shadow_lfm_duration * 100;
    wire [31:0] min_pri_b = shadow_mode_b_duration * 100;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            pri_a <= 100000;
            pri_b <= 130000;
            lfm_start_inc <= 32'd85899346;
            lfm_step <= 32'd257698;
            lfm_duration <= 32'd1000;
            digital_gain <= 16'd32768;
            carrier_inc <= 32'd214748365;
            chip_rate_inc <= 32'd42949673;
            mode_b_duration <= 32'd1300;
            target_mode <= 0;
            bank_toggle_strobe <= 0;
        end else begin
            bank_toggle_strobe <= 0;
            if (commit_req) begin
                pri_a <= (shadow_pri_a < min_pri_a) ? min_pri_a : shadow_pri_a;
                pri_b <= (shadow_pri_b < min_pri_b) ? min_pri_b : shadow_pri_b;
                lfm_start_inc <= shadow_lfm_start_inc;
                lfm_step <= shadow_lfm_step;
                lfm_duration <= shadow_lfm_duration;
                digital_gain <= shadow_digital_gain;
                carrier_inc <= shadow_carrier_inc;
                chip_rate_inc <= shadow_chip_rate_inc;
                mode_b_duration <= shadow_mode_b_duration;
                target_mode <= shadow_target_mode;
            end
            if (lut_commit_req && safe_boundary_strobe) begin
                bank_toggle_strobe <= 1;
            end
        end
    end

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            arready_reg <= 0;
            rvalid_reg <= 0;
            rdata_reg <= 0;
        end else begin
            if (~arready_reg && s_axi_arvalid) begin
                arready_reg <= 1;
                rvalid_reg <= 1;
                case (s_axi_araddr[7:0])
                    8'h00: rdata_reg <= shadow_pri_a;
                    8'h04: rdata_reg <= shadow_pri_b;
                    8'h08: rdata_reg <= shadow_lfm_start_inc;
                    8'h0C: rdata_reg <= shadow_lfm_step;
                    8'h10: rdata_reg <= shadow_lfm_duration;
                    8'h14: rdata_reg <= {30'd0, lut_commit_req, commit_req};
                    8'h18: rdata_reg <= {16'd0, shadow_digital_gain};
                    8'h1C: rdata_reg <= shadow_carrier_inc;
                    8'h20: rdata_reg <= shadow_chip_rate_inc;
                    8'h24: rdata_reg <= shadow_mode_b_duration;
                    8'h28: rdata_reg <= {31'd0, shadow_target_mode};
                    8'h2C: rdata_reg <= {30'd0, active_mode, target_mode};
                    8'h28: rdata_reg <= pri_b;
                    8'h2C: rdata_reg <= carrier_inc;
                    8'h30: rdata_reg <= chip_rate_inc;
                    default: rdata_reg <= 0;
                endcase
            end else if (rvalid_reg && s_axi_rready) begin
                rvalid_reg <= 0;
                arready_reg <= 0;
            end
        end
    end
endmodule
