`timescale 1ns / 1ps

module tb_core_fir;

    reg                clk;
    reg                rst_n;
    reg                clear;
    reg                in_valid;
    reg  signed [15:0] x_in;
    reg         [255:0] coefs_flat;
    wire               out_valid;
    wire signed [15:0] y_out;

    // Instantiate the Device Under Test (DUT)
    core_fir dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .clear      (clear),
        .in_valid   (in_valid),
        .x_in       (x_in),
        .coefs_flat (coefs_flat),
        .out_valid  (out_valid),
        .y_out      (y_out)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Helper task to send one sample
    task send_sample(input signed [15:0] val);
        begin
            @(negedge clk);
            in_valid = 1'b1;
            x_in     = val;
        end
    endtask

    initial begin
        // Initialize signals
        rst_n      = 1'b0;
        clear      = 1'b0;
        in_valid   = 1'b0;
        x_in       = 16'sd0;
        coefs_flat = 256'd0;

        // Simple 2-tap average: h[0] = 0.5 (16384), h[1] = 0.5 (16384)
        coefs_flat[15:0]  = 16'sd16384;
        coefs_flat[31:16] = 16'sd16384;

        // Hold reset for 2 cycles
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        // Pulse clear for 1 cycle
        clear = 1'b1;
        @(negedge clk);
        clear = 1'b0;

        // Stream 5 samples back-to-back
        send_sample(16'sd100);
        send_sample(16'sd200);
        send_sample(16'sd300);
        send_sample(16'sd400);
        send_sample(16'sd500);

        // Stop sending
        @(negedge clk);
        in_valid = 1'b0;
        x_in     = 16'sd0;

        // Wait for pipeline to flush and finish
        repeat (6) @(posedge clk);
        $display("--- Simulation Complete ---");
        $finish;
    end

    // Print every valid output as soon as it arrives
    always @(posedge clk) begin
        if (out_valid)
            $display("t = %0t ns | y_out = %0d", $time, y_out);
    end

endmodule