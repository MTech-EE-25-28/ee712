`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02.04.2026 00:45:50
// Design Name: 
// Module Name: sobel
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module sobel (
    input  wire        clk,
    input  wire        reset,   // synchronous active-low
    input  wire        en,

    input  wire [7:0]  p00, p01, p02,
    input  wire [7:0]  p10, p11, p12,
    input  wire [7:0]  p20, p21, p22,

    output reg  [7:0]  out_pixel
);

    // ---------------- STAGE 1 ----------------
    reg signed [10:0] gx_s1, gy_s1;

    // ---------------- STAGE 2 ----------------
    reg [10:0] abs_gx_s2, abs_gy_s2;

    // ---------------- STAGE 3 ----------------
    reg [11:0] sum_s3;

    always @(posedge clk) begin
        if (!reset) begin
            gx_s1      <= 0;
            gy_s1      <= 0;
            abs_gx_s2  <= 0;
            abs_gy_s2  <= 0;
            sum_s3     <= 0;
            out_pixel  <= 0;
        end
        else begin
            if (en) begin
                // ===== STAGE 1: Sobel convolution =====
                gx_s1 <= ($signed({3'b0,p02}) - $signed({3'b0,p00})) +
                         (($signed({3'b0,p12}) <<< 1) - ($signed({3'b0,p10}) <<< 1)) +
                         ($signed({3'b0,p22}) - $signed({3'b0,p20}));

                gy_s1 <= ($signed({3'b0,p00}) + ($signed({3'b0,p01}) <<< 1) + $signed({3'b0,p02})) -
                         ($signed({3'b0,p20}) + ($signed({3'b0,p21}) <<< 1) + $signed({3'b0,p22}));

                // ===== STAGE 2: Absolute value =====
                abs_gx_s2 <= (gx_s1[10]) ? -gx_s1 : gx_s1;
                abs_gy_s2 <= (gy_s1[10]) ? -gy_s1 : gy_s1;

                // ===== STAGE 3: Magnitude approx + clamp =====
                sum_s3 <= abs_gx_s2 + abs_gy_s2;

                if (sum_s3 > 12'd255)
                    out_pixel <= 8'hFF;
                else
                    out_pixel <= sum_s3[7:0];
            end
            else begin
                // if en=0, output stays stable
                out_pixel <= out_pixel;
            end
        end
    end

endmodule
