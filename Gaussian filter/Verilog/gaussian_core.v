// =============================================================================
// gaussian_core.v
// =============================================================================
// Pipelined 3×3 Gaussian Convolution Engine
//
// This module implements a 3×3 Gaussian blur filter using a weighted
// convolution kernel. It is designed for high-speed streaming applications
// and operates with a 2-stage pipeline for improved timing performance.
//
// ----------------------------------------------------------------------------
// Gaussian Kernel (normalized by 1/16):
//
//      [ 1  2  1 ]
//      [ 2  4  2 ]   × (1/16)
//      [ 1  2  1 ]
//
// ----------------------------------------------------------------------------
// Mathematical Operation:
//
// raw_sum = 1*(p0 + p2 + p6 + p8)
//         + 2*(p1 + p3 + p5 + p7)
//         + 4*(p4)
//
// output = raw_sum >> 4   (division by 16)
//
// ----------------------------------------------------------------------------
// Pipeline Structure:
//
// Stage 0 (Combinational):
//   - Compute weighted sum (raw_sum)
//
// Stage 1 (Register):
//   - Store raw_sum into p1_sum
//
// Stage 2 (Register):
//   - Normalize (divide by 16) and store output
//
// Total Latency = 2 clock cycles
//
// ----------------------------------------------------------------------------
// Reset Behavior:
//
// - Synchronous reset
// - Active LOW (reset = 0 → reset asserted)
//
// ----------------------------------------------------------------------------
// Inputs:
//
// clk          : system clock
// reset        : synchronous active-low reset
// in_pixel_0..8: 3×3 pixel window (row-major order)
//
// ----------------------------------------------------------------------------
// Output:
//
// out_pixel    : 8-bit filtered pixel
//
// ----------------------------------------------------------------------------
// Notes:
//
// - Maximum raw_sum = 4080 → fits in 12 bits
// - Output range fits in 8 bits (0-255)
// - No saturation required after normalization
// =============================================================================

module gaussian_core (
    input  wire        clk,
    input  wire        reset,

    // 3×3 input window (row-major order)
    input  wire [7:0]  in_pixel_0,  // top-left
    input  wire [7:0]  in_pixel_1,  // top-middle
    input  wire [7:0]  in_pixel_2,  // top-right
    input  wire [7:0]  in_pixel_3,  // middle-left
    input  wire [7:0]  in_pixel_4,  // center
    input  wire [7:0]  in_pixel_5,  // middle-right
    input  wire [7:0]  in_pixel_6,  // bottom-left
    input  wire [7:0]  in_pixel_7,  // bottom-middle
    input  wire [7:0]  in_pixel_8,  // bottom-right

    output wire [7:0]  out_pixel
);

//
// =======================
// Stage 0: Weighted Sum
// =======================
//
// Compute Gaussian weighted sum using shift-add operations
//

// Corner pixels (weight = 1)
wire [9:0] corners = {2'b0, in_pixel_0} + {2'b0, in_pixel_2}
                   + {2'b0, in_pixel_6} + {2'b0, in_pixel_8};

// Edge pixels (weight = 2)
wire [9:0] edges = {2'b0, in_pixel_1} + {2'b0, in_pixel_3}
                 + {2'b0, in_pixel_5} + {2'b0, in_pixel_7};

// Center pixel (weight = 4)
wire [9:0] center = {2'b0, in_pixel_4};

// Combine weighted contributions
// edges << 1 = multiply by 2
// center << 2 = multiply by 4
wire [11:0] raw_sum = {2'b0, corners}
                    + {1'b0, edges, 1'b0}
                    + {center, 2'b0};


//
// =======================
// Stage 1: Register Sum
// =======================
//
// Store intermediate result to improve timing
//

reg [11:0] p1_sum;

always @(posedge clk) begin
    if (!reset)
        p1_sum <= 12'd0;
    else
        p1_sum <= raw_sum;
end


//
// =======================
// Stage 2: Normalize Output
// =======================
//
// Divide by 16 using right shift
//

wire [7:0] shifted = p1_sum[11:4];  // equivalent to /16

reg [7:0] out_reg;

always @(posedge clk) begin
    if (!reset)
        out_reg <= 8'd0;
    else
        out_reg <= shifted;
end

//
// =======================
// Final Output
// =======================
//

assign out_pixel = out_reg;

endmodule
