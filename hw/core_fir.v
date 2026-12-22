`timescale 1ns / 1ps

// 16-tap Q1.15 FIR filter core (3-cycle pipeline latency)
module core_fir (
    input                     clk,
    input                     rst_n,      // active-low reset
    input                     clear,      // clears history between blocks
    input                     in_valid,
    input      signed [15:0]  x_in,
    input             [255:0] coefs_flat, // 16 packed Q1.15 coeffs
    output reg                out_valid,
    output reg signed [15:0]  y_out
);

    // ---------------------------------------------------------
    // 1. Unpack coefficients h[0] .. h[15]
    // ---------------------------------------------------------
    wire signed [15:0] h [0:15];
    genvar g;
    generate
        for (g = 0; g < 16; g = g + 1) begin : unpack_coefs
            assign h[g] = $signed(coefs_flat[g*16 +: 16]);
        end
    endgenerate

    // ---------------------------------------------------------
    // 2. Input delay line (stores past 15 samples)
    // ---------------------------------------------------------
    reg signed [15:0] x_hist [0:14];
    integer i;

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            for (i = 0; i < 15; i = i + 1)
                x_hist[i] <= 16'sd0;
        end else if (in_valid) begin
            x_hist[0] <= x_in;
            for (i = 1; i < 15; i = i + 1)
                x_hist[i] <= x_hist[i-1];
        end
    end

    // Combine current x_in with past 15 samples so multipliers
    // don't have to wait an extra cycle
    wire signed [15:0] taps [0:15];
    assign taps[0] = x_in;
    generate
        for (g = 1; g < 16; g = g + 1) begin : build_taps
            assign taps[g] = x_hist[g-1];
        end
    endgenerate

    // ---------------------------------------------------------
    // Stage 1: Multiply (16b x 16b -> 32b signed)
    // ---------------------------------------------------------
    reg signed [31:0] mult_reg [0:15];
    reg               valid_s1;
    integer k;

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            valid_s1 <= 1'b0;
            for (k = 0; k < 16; k = k + 1)
                mult_reg[k] <= 32'sd0;
        end else begin
            valid_s1 <= in_valid;
            if (in_valid) begin
                for (k = 0; k < 16; k = k + 1)
                    mult_reg[k] <= taps[k] * h[k];
            end
        end
    end

    // ---------------------------------------------------------
    // Stage 2: Sum all 16 products (sign-extended to 36 bits)
    // ---------------------------------------------------------
    reg signed [35:0] sum_next;
    reg signed [35:0] sum_reg;
    reg               valid_s2;
    integer m;

    always @(*) begin
        sum_next = 36'sd0;
        for (m = 0; m < 16; m = m + 1)
            sum_next = sum_next + {{4{mult_reg[m][31]}}, mult_reg[m]};
    end

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            valid_s2 <= 1'b0;
            sum_reg  <= 36'sd0;
        end else begin
            valid_s2 <= valid_s1;
            sum_reg  <= sum_next;
        end
    end

    // ---------------------------------------------------------
    // Stage 3: Round (+0.5 LSB), shift back to Q1.15, saturate
    // ---------------------------------------------------------
    wire signed [35:0] rounded = sum_reg + 36'sh000004000;
    wire signed [35:0] shifted = rounded >>> 15;

    always @(posedge clk) begin
        if (!rst_n || clear) begin
            out_valid <= 1'b0;
            y_out     <= 16'sd0;
        end else begin
            out_valid <= valid_s2;
            if (shifted > 36'sd32767)
                y_out <= 16'sd32767;
            else if (shifted < -36'sd32768)
                y_out <= -16'sd32768;
            else
                y_out <= shifted[15:0];
        end
    end

endmodule