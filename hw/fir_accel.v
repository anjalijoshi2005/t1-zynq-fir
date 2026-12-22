`timescale 1ns / 1ps

module fir_accel #(
    parameter integer DATA_WIDTH = 32,
    parameter integer ADDR_WIDTH = 12
)(
    input  wire                   s_axi_aclk,
    input  wire                   s_axi_aresetn,

    // AXI4-Lite Write Address
    input  wire [ADDR_WIDTH-1:0]  s_axi_awaddr,
    input  wire                   s_axi_awvalid,
    output reg                    s_axi_awready,

    // AXI4-Lite Write Data
    input  wire [DATA_WIDTH-1:0]  s_axi_wdata,
    input  wire [3:0]             s_axi_wstrb,
    input  wire                   s_axi_wvalid,
    output reg                    s_axi_wready,

    // AXI4-Lite Write Response
    output reg  [1:0]             s_axi_bresp,
    output reg                    s_axi_bvalid,
    input  wire                   s_axi_bready,

    // AXI4-Lite Read Address
    input  wire [ADDR_WIDTH-1:0]  s_axi_araddr,
    input  wire                   s_axi_arvalid,
    output reg                    s_axi_arready,

    // AXI4-Lite Read Data
    output reg  [DATA_WIDTH-1:0]  s_axi_rdata,
    output reg  [1:0]             s_axi_rresp,
    output reg                    s_axi_rvalid,
    input  wire                   s_axi_rready
);

    // ---------------------------------------------------------
    // Register & buffer storage
    // ---------------------------------------------------------
    reg [8:0]         n_samples;            // 0..256
    reg signed [15:0] coefs   [0:15];
    reg signed [15:0] in_buf  [0:255];
    reg signed [15:0] out_buf [0:255];

    reg               start_pulse;
    reg               busy;
    reg               done;

    // Pack coefficients into 256-bit bus for core_fir
    wire [255:0] coefs_flat;
    genvar g;
    generate
        for (g = 0; g < 16; g = g + 1) begin : pack_coefs
            assign coefs_flat[g*16 +: 16] = coefs[g];
        end
    endgenerate

    // ---------------------------------------------------------
    // Instantiate core_fir
    // ---------------------------------------------------------
    reg                fir_clear;
    reg                fir_in_valid;
    reg  signed [15:0] fir_x_in;
    wire               fir_out_valid;
    wire signed [15:0] fir_y_out;

    core_fir u_core_fir (
        .clk        (s_axi_aclk),
        .rst_n      (s_axi_aresetn),
        .clear      (fir_clear),
        .in_valid   (fir_in_valid),
        .x_in       (fir_x_in),
        .coefs_flat (coefs_flat),
        .out_valid  (fir_out_valid),
        .y_out      (fir_y_out)
    );

    // ---------------------------------------------------------
    // Block-run FSM: IDLE -> CLEAR -> RUN -> IDLE
    // ---------------------------------------------------------
    localparam ST_IDLE  = 2'd0,
               ST_CLEAR = 2'd1,
               ST_RUN   = 2'd2;

    reg [1:0] state;
    reg [8:0] in_idx;
    reg [8:0] out_idx;

    integer idx;
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            state        <= ST_IDLE;
            busy         <= 1'b0;
            done         <= 1'b0;
            fir_clear    <= 1'b0;
            fir_in_valid <= 1'b0;
            fir_x_in     <= 16'sd0;
            in_idx       <= 9'd0;
            out_idx      <= 9'd0;
        end else begin
            // Default single-cycle pulses
            fir_clear    <= 1'b0;
            fir_in_valid <= 1'b0;

            case (state)
                ST_IDLE: begin
                    if (start_pulse && n_samples != 9'd0) begin
                        busy      <= 1'b1;
                        done      <= 1'b0;
                        fir_clear <= 1'b1;
                        in_idx    <= 9'd0;
                        out_idx   <= 9'd0;
                        state     <= ST_CLEAR;
                    end
                end

                ST_CLEAR: begin
                    // 1-cycle settle after clear pulse
                    state <= ST_RUN;
                end

                ST_RUN: begin
                    // Feed input samples into core_fir
                    if (in_idx < n_samples) begin
                        fir_in_valid <= 1'b1;
                        fir_x_in     <= in_buf[in_idx[7:0]];
                        in_idx       <= in_idx + 9'd1;
                    end

                    // Capture valid outputs from core_fir
                    if (fir_out_valid) begin
                        out_buf[out_idx[7:0]] <= fir_y_out;
                        if (out_idx == n_samples - 9'd1) begin
                            busy  <= 1'b0;
                            done  <= 1'b1;
                            state <= ST_IDLE;
                        end else begin
                            out_idx <= out_idx + 9'd1;
                        end
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

    // ---------------------------------------------------------
    // AXI4-Lite Write Channel
    // ---------------------------------------------------------
    reg aw_en;
    reg [ADDR_WIDTH-1:0] awaddr_reg;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bvalid  <= 1'b0;
            s_axi_bresp   <= 2'b00;
            aw_en         <= 1'b1;
            awaddr_reg    <= {ADDR_WIDTH{1'b0}};
            start_pulse   <= 1'b0;
            n_samples     <= 9'd0;
            for (idx = 0; idx < 16; idx = idx + 1)
                coefs[idx] <= 16'sd0;
        end else begin
            start_pulse <= 1'b0;

            // Accept write address + data together
            if (~s_axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en) begin
                s_axi_awready <= 1'b1;
                s_axi_wready  <= 1'b1;
                awaddr_reg    <= s_axi_awaddr;
                aw_en         <= 1'b0;
            end else if (s_axi_bready && s_axi_bvalid) begin
                s_axi_awready <= 1'b0;
                s_axi_wready  <= 1'b0;
                aw_en         <= 1'b1;
            end else begin
                s_axi_awready <= 1'b0;
                s_axi_wready  <= 1'b0;
            end

            // Perform register write
            if (s_axi_awready && s_axi_awvalid && s_axi_wready && s_axi_wvalid) begin
                if (awaddr_reg == 12'h000 && s_axi_wdata[0]) begin
                    start_pulse <= 1'b1;
                end else if (awaddr_reg == 12'h008) begin
                    n_samples <= s_axi_wdata[8:0];
                end else if (awaddr_reg >= 12'h010 && awaddr_reg <= 12'h04C) begin
                    coefs[awaddr_reg[5:2] - 4'd4] <= s_axi_wdata[15:0];
                end else if (awaddr_reg >= 12'h400 && awaddr_reg <= 12'h7FC) begin
                    in_buf[awaddr_reg[9:2]] <= s_axi_wdata[15:0];
                end

                s_axi_bvalid <= 1'b1;
                s_axi_bresp  <= 2'b00; // OKAY
            end else if (s_axi_bready && s_axi_bvalid) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // ---------------------------------------------------------
    // AXI4-Lite Read Channel
    // ---------------------------------------------------------
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rresp   <= 2'b00;
            s_axi_rdata   <= 32'd0;
        end else begin
            if (~s_axi_arready && s_axi_arvalid) begin
                s_axi_arready <= 1'b1;
                s_axi_rvalid  <= 1'b1;
                s_axi_rresp   <= 2'b00; // OKAY

                if (s_axi_araddr == 12'h004) begin
                    s_axi_rdata <= {30'd0, done, busy};
                end else if (s_axi_araddr == 12'h008) begin
                    s_axi_rdata <= {23'd0, n_samples};
                end else if (s_axi_araddr >= 12'h010 && s_axi_araddr <= 12'h04C) begin
                    s_axi_rdata <= {{16{coefs[s_axi_araddr[5:2] - 4'd4][15]}}, coefs[s_axi_araddr[5:2] - 4'd4]};
                end else if (s_axi_araddr >= 12'h400 && s_axi_araddr <= 12'h7FC) begin
                    s_axi_rdata <= {{16{in_buf[s_axi_araddr[9:2]][15]}}, in_buf[s_axi_araddr[9:2]]};
                end else if (s_axi_araddr >= 12'h800 && s_axi_araddr <= 12'hBFC) begin
                    s_axi_rdata <= {{16{out_buf[s_axi_araddr[9:2]][15]}}, out_buf[s_axi_araddr[9:2]]};
                end else begin
                    s_axi_rdata <= 32'd0;
                end
            end else begin
                s_axi_arready <= 1'b0;
                if (s_axi_rvalid && s_axi_rready)
                    s_axi_rvalid <= 1'b0;
            end
        end
    end

endmodule