// ============================================================================
// File        : digital_controller.v
// Project     : Swynex Technologies — VLSI Design Internship (Task 01)
// Description : Synthesizable Verilog-2001 RTL for the simulated digital
//               controller derived from synthetic input practice-data.csv.
// Boolean Eq. : output_y = (~reset) & enable & input_a & input_b
// Reset/Clock : Active-high reset (highest priority); synchronous option
//               sampled on posedge clk. enable=0 forces output_y=0.
// Data Notice : Fictional practice specification; no real client data.
// ============================================================================

`timescale 1ns/1ps

// ----------------------------------------------------------------------------
// 1. Pure combinational model (matches 16-row truth table with 0-cycle latency)
// ----------------------------------------------------------------------------
module digital_controller_comb (
    input  wire reset,
    input  wire enable,
    input  wire input_a,
    input  wire input_b,
    output wire output_y
);
    // Priority: reset=1 -> 0; else enable=0 -> 0; else input_a & input_b
    assign output_y = (~reset) & enable & input_a & input_b;
endmodule

// ----------------------------------------------------------------------------
// 2. Synchronous clocked model (registered output, active-high sync reset)
//    Recommended for glitch-free controller integration on a single clk domain
// ----------------------------------------------------------------------------
module digital_controller_sync (
    input  wire clk,       // Positive-edge triggered clock (nominal 100 MHz)
    input  wire reset,     // Active-high synchronous reset (highest priority)
    input  wire enable,    // Active-high enable; 0 forces output_y to 1'b0
    input  wire input_a,   // 1-bit binary operand A
    input  wire input_b,   // 1-bit binary operand B
    output reg  output_y   // Registered 1-bit controller output
);
    always @(posedge clk) begin
        if (reset) begin
            output_y <= 1'b0;
        end else if (enable) begin
            output_y <= input_a & input_b;
        end else begin
            // Matches practice-data.csv T01-T04: enable=0 drives 0 (not hold)
            output_y <= 1'b0;
        end
    end
endmodule
