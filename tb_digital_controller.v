// ============================================================================
// File        : tb_digital_controller.v
// Project     : Swynex Technologies — VLSI Design Internship (Task 01)
// Description : Self-checking Verilog-2001 testbench for both combinational
//               and synchronous digital controller modules.
// Usage       : iverilog -o sim.out rtl/digital_controller.v rtl/tb_digital_controller.v
//               vvp sim.out
// Note        : Provided as a ready-to-run HDL companion. Local validation
//               evidence in working_outputs/ was produced by scripts/validate_logic.ps1.
// ============================================================================

`timescale 1ns/1ps

module tb_digital_controller;
    reg  clk;
    reg  reset;
    reg  enable;
    reg  input_a;
    reg  input_b;
    wire y_comb;
    wire y_sync;

    integer i;
    integer errors;
    reg expected;

    // Instantiate combinational DUT
    digital_controller_comb u_comb (
        .reset    (reset),
        .enable   (enable),
        .input_a  (input_a),
        .input_b  (input_b),
        .output_y (y_comb)
    );

    // Instantiate synchronous DUT
    digital_controller_sync u_sync (
        .clk      (clk),
        .reset    (reset),
        .enable   (enable),
        .input_a  (input_a),
        .input_b  (input_b),
        .output_y (y_sync)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        errors = 0;
        reset = 1'b1; enable = 1'b0; input_a = 1'b0; input_b = 1'b0;

        // Hold synchronous reset for 2 rising edges
        repeat (2) @(posedge clk);
        #1;
        if (y_sync !== 1'b0) begin
            $display("FAIL [STARTUP_RESET]: expected y_sync=0, got %b", y_sync);
            errors = errors + 1;
        end

        // Exhaustive 16-row truth-table verification (matches T01..T16)
        for (i = 0; i < 16; i = i + 1) begin
            @(negedge clk);
            {reset, enable, input_a, input_b} = i[3:0];
            expected = (~reset) & enable & input_a & input_b;

            #1; // Check combinational output
            if (y_comb !== expected) begin
                $display("FAIL [COMB vec=%b]: expected=%b observed=%b", i[3:0], expected, y_comb);
                errors = errors + 1;
            end

            @(posedge clk); // Check synchronous registered output
            #1;
            if (y_sync !== expected) begin
                $display("FAIL [SYNC vec=%b]: expected=%b observed=%b", i[3:0], expected, y_sync);
                errors = errors + 1;
            end
        end

        // Targeted reset override test: drive output=1, then assert reset=1 with enable=a=b=1
        @(negedge clk);
        reset = 1'b0; enable = 1'b1; input_a = 1'b1; input_b = 1'b1;
        @(posedge clk); #1;
        if (y_sync !== 1'b1) begin
            $display("FAIL [PRE_RESET_ASSERT]: expected y_sync=1, got %b", y_sync);
            errors = errors + 1;
        end

        @(negedge clk);
        reset = 1'b1; // Override active high
        @(posedge clk); #1;
        if (y_sync !== 1'b0) begin
            $display("FAIL [RESET_OVERRIDE]: expected y_sync=0, got %b", y_sync);
            errors = errors + 1;
        end

        // Targeted disable-clears-output test: drive output=1, then drop enable=0
        @(negedge clk);
        reset = 1'b0; enable = 1'b1; input_a = 1'b1; input_b = 1'b1;
        @(posedge clk); #1;
        @(negedge clk);
        enable = 1'b0; // Must clear output to 0, not hold 1
        @(posedge clk); #1;
        if (y_sync !== 1'b0) begin
            $display("FAIL [ENABLE_DISABLE_CLEAR]: expected y_sync=0, got %b", y_sync);
            errors = errors + 1;
        end

        if (errors == 0) begin
            $display("PASS: All 16 truth-table vectors and targeted clock/reset tests passed (0 errors).");
        end else begin
            $display("FAIL: %0d error(s) detected.", errors);
        end
        $finish;
    end
endmodule
