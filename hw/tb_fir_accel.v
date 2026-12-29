`timescale 1ns / 1ps

module tb_fir_accel;

    localparam integer DATA_WIDTH = 32;
    localparam integer ADDR_WIDTH = 12;
    localparam integer N_TAPS     = 16;
    localparam integer N_SAMPLES  = 256;

    // Register map offsets (matches fir_accel.v & interface_freeze.md)
    localparam [ADDR_WIDTH-1:0] ADDR_CTRL      = 12'h000;
    localparam [ADDR_WIDTH-1:0] ADDR_STATUS    = 12'h004;
    localparam [ADDR_WIDTH-1:0] ADDR_N_SAMPLES = 12'h008;
    localparam [ADDR_WIDTH-1:0] ADDR_COEF_BASE = 12'h010;
    localparam [ADDR_WIDTH-1:0] ADDR_IN_BASE   = 12'h400;
    localparam [ADDR_WIDTH-1:0] ADDR_OUT_BASE  = 12'h800;

    // Clock & reset
    reg  clk   = 1'b0;
    reg  rst_n = 1'b0;
    always #5 clk = ~clk; // 100 MHz

    // AXI4-Lite signals
    reg  [ADDR_WIDTH-1:0] s_axi_awaddr  = 0;
    reg                   s_axi_awvalid = 0;
    wire                  s_axi_awready;

    reg  [DATA_WIDTH-1:0] s_axi_wdata   = 0;
    reg  [3:0]            s_axi_wstrb   = 4'hF;
    reg                   s_axi_wvalid  = 0;
    wire                  s_axi_wready;

    wire [1:0]            s_axi_bresp;
    wire                  s_axi_bvalid;
    reg                   s_axi_bready  = 0;

    reg  [ADDR_WIDTH-1:0] s_axi_araddr  = 0;
    reg                   s_axi_arvalid = 0;
    wire                  s_axi_arready;

    wire [DATA_WIDTH-1:0] s_axi_rdata;
    wire [1:0]            s_axi_rresp;
    wire                  s_axi_rvalid;
    reg                   s_axi_rready  = 0;

    // Instantiate DUT (AXI4-Lite wrapper + core_fir)
    fir_accel #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH)
    ) dut (
        .s_axi_aclk    (clk),
        .s_axi_aresetn (rst_n),
        .s_axi_awaddr  (s_axi_awaddr),
        .s_axi_awvalid (s_axi_awvalid),
        .s_axi_awready (s_axi_awready),
        .s_axi_wdata   (s_axi_wdata),
        .s_axi_wstrb   (s_axi_wstrb),
        .s_axi_wvalid  (s_axi_wvalid),
        .s_axi_wready  (s_axi_wready),
        .s_axi_bresp   (s_axi_bresp),
        .s_axi_bvalid  (s_axi_bvalid),
        .s_axi_bready  (s_axi_bready),
        .s_axi_araddr  (s_axi_araddr),
        .s_axi_arvalid (s_axi_arvalid),
        .s_axi_arready (s_axi_arready),
        .s_axi_rdata   (s_axi_rdata),
        .s_axi_rresp   (s_axi_rresp),
        .s_axi_rvalid  (s_axi_rvalid),
        .s_axi_rready  (s_axi_rready)
    );

    // Vector storage
    reg signed [15:0] h_vec     [0:N_TAPS-1];
    reg signed [15:0] x_vec     [0:N_SAMPLES-1];
    reg signed [15:0] y_exp_vec [0:N_SAMPLES-1];

    integer total_mismatches = 0;
    integer total_tests      = 0;

    // ---------------------------------------------------------
    // AXI4-Lite Write Task
    // ---------------------------------------------------------
    task axi_write;
        input [ADDR_WIDTH-1:0] addr;
        input [DATA_WIDTH-1:0] data;
        begin
            @(posedge clk);
            s_axi_awaddr  <= addr;
            s_axi_awvalid <= 1'b1;
            s_axi_wdata   <= data;
            s_axi_wstrb   <= 4'hF;
            s_axi_wvalid  <= 1'b1;
            s_axi_bready  <= 1'b1;

            // Wait until both address & data are accepted
            wait (s_axi_awready && s_axi_wready);
            @(posedge clk);
            s_axi_awvalid <= 1'b0;
            s_axi_wvalid  <= 1'b0;

            // Wait for write response
            wait (s_axi_bvalid);
            @(posedge clk);
            s_axi_bready  <= 1'b0;
        end
    endtask

    // ---------------------------------------------------------
    // AXI4-Lite Read Task
    // ---------------------------------------------------------
    task axi_read;
        input  [ADDR_WIDTH-1:0] addr;
        output [DATA_WIDTH-1:0] data;
        begin
            @(posedge clk);
            s_axi_araddr  <= addr;
            s_axi_arvalid <= 1'b1;
            s_axi_rready  <= 1'b1;

            wait (s_axi_arready);
            @(posedge clk);
            s_axi_arvalid <= 1'b0;

            wait (s_axi_rvalid);
            data = s_axi_rdata;
            @(posedge clk);
            s_axi_rready  <= 1'b0;
        end
    endtask

    // ---------------------------------------------------------
    // Run one full block test over AXI4-Lite & check outputs
    // ---------------------------------------------------------
    task run_vector_test;
        input [8*32-1:0] test_name;
        integer i;
        integer mismatches;
        integer poll_cnt;
        reg [31:0] status_val;
        reg [31:0] rdata_val;
        reg signed [15:0] got_y;
        begin
            mismatches = 0;
            total_tests = total_tests + 1;

            // 1. Write 16 coefficients
            for (i = 0; i < N_TAPS; i = i + 1) begin
                axi_write(ADDR_COEF_BASE + (i << 2), {{16{h_vec[i][15]}}, h_vec[i]});
            end

            // 2. Write N_SAMPLES
            axi_write(ADDR_N_SAMPLES, N_SAMPLES);

            // 3. Write input samples
            for (i = 0; i < N_SAMPLES; i = i + 1) begin
                axi_write(ADDR_IN_BASE + (i << 2), {{16{x_vec[i][15]}}, x_vec[i]});
            end

            // 4. Pulse CTRL.start = 1
            axi_write(ADDR_CTRL, 32'h0000_0001);

            // 5. Poll STATUS until done (bit 1) goes high
            status_val = 32'd0;
            poll_cnt   = 0;
            while (status_val[1] == 1'b0 && poll_cnt < 2000) begin
                axi_read(ADDR_STATUS, status_val);
                poll_cnt = poll_cnt + 1;
            end

            if (status_val[1] == 1'b0) begin
                $display("[FAIL] %0s : TIMEOUT waiting for STATUS.done!", test_name);
                total_mismatches = total_mismatches + N_SAMPLES;
            end else begin
                // 6. Read OUT_BUF and compare against expected
                for (i = 0; i < N_SAMPLES; i = i + 1) begin
                    axi_read(ADDR_OUT_BASE + (i << 2), rdata_val);
                    got_y = rdata_val[15:0];
                    if (got_y !== y_exp_vec[i]) begin
                        if (mismatches < 5) begin
                            $display("  [MISMATCH] %0s idx=%0d : got=%0d (0x%04h), exp=%0d (0x%04h)",
                                     test_name, i, got_y, got_y, y_exp_vec[i], y_exp_vec[i]);
                        end
                        mismatches = mismatches + 1;
                    end
                end

                if (mismatches == 0) begin
                    $display("[PASS] %0s : %0d/%0d samples bit-exact (0 mismatches)",
                             test_name, N_SAMPLES, N_SAMPLES);
                end else begin
                    $display("[FAIL] %0s : %0d/%0d mismatches",
                             test_name, mismatches, N_SAMPLES);
                end
                total_mismatches = total_mismatches + mismatches;
            end
        end
    endtask

    // ---------------------------------------------------------
    // Main test sequence
    // ---------------------------------------------------------
    integer n, t;
    reg signed [35:0] acc;
    reg signed [35:0] rnd;
    reg signed [35:0] shf;

    initial begin
        $display("========================================================");
        $display("  Self-Checking AXI4-Lite + core_fir Testbench");
        $display("========================================================");

        // Apply active-low reset
        rst_n = 1'b0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        // Vector set 1: 01_zeros
        $readmemh("01_zeros_h.hex", h_vec);
        $readmemh("01_zeros_x.hex", x_vec);
        $readmemh("01_zeros_y_expected.hex", y_exp_vec);
        run_vector_test("01_zeros");

        // Vector set 2: 02_impulse
        $readmemh("02_impulse_h.hex", h_vec);
        $readmemh("02_impulse_x.hex", x_vec);
        $readmemh("02_impulse_y_expected.hex", y_exp_vec);
        run_vector_test("02_impulse");

        // Vector set 3: 03_max_sat
        $readmemh("03_max_sat_h.hex", h_vec);
        $readmemh("03_max_sat_x.hex", x_vec);
        $readmemh("03_max_sat_y_expected.hex", y_exp_vec);
        run_vector_test("03_max_sat");

        // Vector set 4: 04_alt_minmax
        $readmemh("04_alt_minmax_h.hex", h_vec);
        $readmemh("04_alt_minmax_x.hex", x_vec);
        $readmemh("04_alt_minmax_y_expected.hex", y_exp_vec);
        run_vector_test("04_alt_minmax");

        // Vector set 5: 05_random_0
        $readmemh("05_random_0_h.hex", h_vec);
        $readmemh("05_random_0_x.hex", x_vec);
        $readmemh("05_random_0_y_expected.hex", y_exp_vec);
        run_vector_test("05_random_0");

        // Vector set 6: Worst-case corner (all taps & inputs = -32768)
        for (t = 0; t < N_TAPS; t = t + 1)
            h_vec[t] = -16'sd32768;
        for (n = 0; n < N_SAMPLES; n = n + 1)
            x_vec[n] = -16'sd32768;

        // Compute golden Q1.15 output with 36-bit sum + 0x4000 rounding + saturation
        for (n = 0; n < N_SAMPLES; n = n + 1) begin
            acc = 36'sd0;
            for (t = 0; t < N_TAPS; t = t + 1) begin
                if (n >= t)
                    acc = acc + ($signed(x_vec[n - t]) * $signed(h_vec[t]));
            end
            rnd = acc + 36'sh000004000;
            shf = rnd >>> 15;
            if (shf > 36'sd32767)
                y_exp_vec[n] = 16'sd32767;
            else if (shf < -36'sd32768)
                y_exp_vec[n] = -16'sd32768;
            else
                y_exp_vec[n] = shf[15:0];
        end
        run_vector_test("06_worst_case_neg32768");

        $display("========================================================");
        if (total_mismatches == 0)
            $display("OVERALL RESULT: PASS (%0d/%0d vector sets, 0 mismatches)", total_tests, total_tests);
        else
            $display("OVERALL RESULT: FAIL (%0d total mismatches)", total_mismatches);
        $display("========================================================");
        $finish;
    end

endmodule