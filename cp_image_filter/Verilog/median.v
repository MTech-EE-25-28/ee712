
// 9-element combinational odd-even transposition sort to find median
// A single output register captures the median at the end of the pipeline.
// Latency : 6 clock cycle.
// Reset   : synchronous, active-low (!rst) — clears the output register.
//
// cmp_swap port order: (a, b, max, min) - ascending sort
// after swap: lower-index position receives min, higher receives max
module median (
    input  wire        clk, reset, en, start,
    input  wire [7:0]  in_pixel_0, in_pixel_1, in_pixel_2,
    input  wire [7:0]  in_pixel_3, in_pixel_4, in_pixel_5,
    input  wire [7:0]  in_pixel_6, in_pixel_7, in_pixel_8,
    output wire [7:0]  out_pixel
);

// pipeline stage 0 - reg inputs
reg [7:0] rs0_v0, rs0_v1, rs0_v2, rs0_v3, rs0_v4, rs0_v5, rs0_v6, rs0_v7, rs0_v8;

always @(posedge clk) begin
    if (!reset) begin
        rs0_v0 <= 8'd0; rs0_v1 <= 8'd0; rs0_v2 <= 8'd0; rs0_v3 <= 8'd0;
        rs0_v4 <= 8'd0; rs0_v5 <= 8'd0; rs0_v6 <= 8'd0; rs0_v7 <= 8'd0;
        rs0_v8 <= 8'd0;
    end else if (en) begin
        rs0_v0 <= in_pixel_0; rs0_v1 <= in_pixel_1; rs0_v2 <= in_pixel_2;
        rs0_v3 <= in_pixel_3; rs0_v4 <= in_pixel_4; rs0_v5 <= in_pixel_5;
        rs0_v6 <= in_pixel_6; rs0_v7 <= in_pixel_7; rs0_v8 <= in_pixel_8;
    end
end

// Stage 1 : Even — cs(0,1)  cs(2,3)  cs(4,5)  cs(6,7)   pass 8
wire [7:0] s1_v0, s1_v1, s1_v2, s1_v3, s1_v4, s1_v5, s1_v6, s1_v7;
cmp_swap cs1_0 (rs0_v0, rs0_v1, s1_v1, s1_v0);
cmp_swap cs1_1 (rs0_v2, rs0_v3, s1_v3, s1_v2);
cmp_swap cs1_2 (rs0_v4, rs0_v5, s1_v5, s1_v4);
cmp_swap cs1_3 (rs0_v6, rs0_v7, s1_v7, s1_v6);
wire [7:0] s1_v8 = rs0_v8;

// Stage 2 : Odd  — pass 0;  cs(1,2)  cs(3,4)  cs(5,6)  cs(7,8)
wire [7:0] s2_v1, s2_v2, s2_v3, s2_v4, s2_v5, s2_v6, s2_v7, s2_v8;
cmp_swap cs2_0 (s1_v1, s1_v2, s2_v2, s2_v1);
cmp_swap cs2_1 (s1_v3, s1_v4, s2_v4, s2_v3);
cmp_swap cs2_2 (s1_v5, s1_v6, s2_v6, s2_v5);
cmp_swap cs2_3 (s1_v7, s1_v8, s2_v8, s2_v7);
wire [7:0] s2_v0 = s1_v0;

// pipeline stage 1
reg [7:0] rs2_v0, rs2_v1, rs2_v2, rs2_v3, rs2_v4, rs2_v5, rs2_v6, rs2_v7, rs2_v8;

always @(posedge clk) begin
    if (!reset) begin
        rs2_v0 <= 8'd0; rs2_v1 <= 8'd0; rs2_v2 <= 8'd0; rs2_v3 <= 8'd0;
        rs2_v4 <= 8'd0; rs2_v5 <= 8'd0; rs2_v6 <= 8'd0; rs2_v7 <= 8'd0;
        rs2_v8 <= 8'd0;
    end else if (en) begin
        rs2_v0 <= s2_v0; rs2_v1 <= s2_v1; rs2_v2 <= s2_v2; rs2_v3 <= s2_v3;
        rs2_v4 <= s2_v4; rs2_v5 <= s2_v5; rs2_v6 <= s2_v6; rs2_v7 <= s2_v7;
        rs2_v8 <= s2_v8;
    end
end

// Stage 3 : Even — cs(0,1)  cs(2,3)  cs(4,5)  cs(6,7)   pass 8
wire [7:0] s3_v0, s3_v1, s3_v2, s3_v3, s3_v4, s3_v5, s3_v6, s3_v7;
cmp_swap cs3_0 (rs2_v0, rs2_v1, s3_v1, s3_v0);
cmp_swap cs3_1 (rs2_v2, rs2_v3, s3_v3, s3_v2);
cmp_swap cs3_2 (rs2_v4, rs2_v5, s3_v5, s3_v4);
cmp_swap cs3_3 (rs2_v6, rs2_v7, s3_v7, s3_v6);
wire [7:0] s3_v8 = s2_v8;

// Stage 4 : Odd  — pass 0;  cs(1,2)  cs(3,4)  cs(5,6)  cs(7,8)
wire [7:0] s4_v1, s4_v2, s4_v3, s4_v4, s4_v5, s4_v6, s4_v7, s4_v8;
cmp_swap cs4_0 (s3_v1, s3_v2, s4_v2, s4_v1);
cmp_swap cs4_1 (s3_v3, s3_v4, s4_v4, s4_v3);
cmp_swap cs4_2 (s3_v5, s3_v6, s4_v6, s4_v5);
cmp_swap cs4_3 (s3_v7, s3_v8, s4_v8, s4_v7);
wire [7:0] s4_v0 = s3_v0;

// pipeline stage 2
reg [7:0] rs4_v0, rs4_v1, rs4_v2, rs4_v3, rs4_v4, rs4_v5, rs4_v6, rs4_v7, rs4_v8;

always @(posedge clk) begin
    if (!reset) begin
        rs4_v0 <= 8'd0; rs4_v1 <= 8'd0; rs4_v2 <= 8'd0; rs4_v3 <= 8'd0;
        rs4_v4 <= 8'd0; rs4_v5 <= 8'd0; rs4_v6 <= 8'd0; rs4_v7 <= 8'd0;
        rs4_v8 <= 8'd0;
    end else if (en) begin
        rs4_v0 <= s4_v0; rs4_v1 <= s4_v1; rs4_v2 <= s4_v2; rs4_v3 <= s4_v3;
        rs4_v4 <= s4_v4; rs4_v5 <= s4_v5; rs4_v6 <= s4_v6; rs4_v7 <= s4_v7;
        rs4_v8 <= s4_v8;
    end
end

// Stage 5 : Even — cs(0,1)  cs(2,3)  cs(4,5)  cs(6,7)   pass 8
wire [7:0] s5_v0, s5_v1, s5_v2, s5_v3, s5_v4, s5_v5, s5_v6, s5_v7;
cmp_swap cs5_0 (rs4_v0, rs4_v1, s5_v1, s5_v0);
cmp_swap cs5_1 (rs4_v2, rs4_v3, s5_v3, s5_v2);
cmp_swap cs5_2 (rs4_v4, rs4_v5, s5_v5, s5_v4);
cmp_swap cs5_3 (rs4_v6, rs4_v7, s5_v7, s5_v6);
wire [7:0] s5_v8 = rs4_v8;

// Stage 6 : Odd  — pass 0;  cs(1,2)  cs(3,4)  cs(5,6)  cs(7,8)
wire [7:0] s6_v1, s6_v2, s6_v3, s6_v4, s6_v5, s6_v6, s6_v7, s6_v8;
cmp_swap cs6_0 (s5_v1, s5_v2, s6_v2, s6_v1);
cmp_swap cs6_1 (s5_v3, s5_v4, s6_v4, s6_v3);
cmp_swap cs6_2 (s5_v5, s5_v6, s6_v6, s6_v5);
cmp_swap cs6_3 (s5_v7, s5_v8, s6_v8, s6_v7);
wire [7:0] s6_v0 = s5_v0;

// pipeline stage 3
reg [7:0] rs6_v0, rs6_v1, rs6_v2, rs6_v3, rs6_v4, rs6_v5, rs6_v6, rs6_v7, rs6_v8;

always @(posedge clk) begin
    if (!reset) begin
        rs6_v0 <= 8'd0; rs6_v1 <= 8'd0; rs6_v2 <= 8'd0; rs6_v3 <= 8'd0;
        rs6_v4 <= 8'd0; rs6_v5 <= 8'd0; rs6_v6 <= 8'd0; rs6_v7 <= 8'd0;
        rs6_v8 <= 8'd0;
    end else if (en) begin
        rs6_v0 <= s6_v0; rs6_v1 <= s6_v1; rs6_v2 <= s6_v2; rs6_v3 <= s6_v3;
        rs6_v4 <= s6_v4; rs6_v5 <= s6_v5; rs6_v6 <= s6_v6; rs6_v7 <= s6_v7;
        rs6_v8 <= s6_v8;
    end
end

// Stage 7 : Even — cs(0,1)  cs(2,3)  cs(4,5)  cs(6,7)   pass 8
wire [7:0] s7_v0, s7_v1, s7_v2, s7_v3, s7_v4, s7_v5, s7_v6, s7_v7;
cmp_swap cs7_0 (rs6_v0, rs6_v1, s7_v1, s7_v0);
cmp_swap cs7_1 (rs6_v2, rs6_v3, s7_v3, s7_v2);
cmp_swap cs7_2 (rs6_v4, rs6_v5, s7_v5, s7_v4);
cmp_swap cs7_3 (rs6_v6, rs6_v7, s7_v7, s7_v6);
wire [7:0] s7_v8 = rs6_v8;

// Stage 8 : Odd  — pass 0;  cs(1,2)  cs(3,4)  cs(5,6)  cs(7,8)
wire [7:0] s8_v1, s8_v2, s8_v3, s8_v4, s8_v5, s8_v6, s8_v7, s8_v8;
cmp_swap cs8_0 (s7_v1, s7_v2, s8_v2, s8_v1);
cmp_swap cs8_1 (s7_v3, s7_v4, s8_v4, s8_v3);
cmp_swap cs8_2 (s7_v5, s7_v6, s8_v6, s8_v5);
cmp_swap cs8_3 (s7_v7, s7_v8, s8_v8, s8_v7);
wire [7:0] s8_v0 = s7_v0;

// pipeline stage 4
reg [7:0] rs8_v4, rs8_v5;

always @(posedge clk) begin
    if (!reset) begin
        rs8_v4 <= 8'd0; rs8_v5 <= 8'd0;
    end else if (en) begin
        rs8_v4 <= s8_v4; rs8_v5 <= s8_v5;
    end
end

// Stage 9 : Even — only cs(4,5) matters; median = position 4 = min
wire [7:0] s9_v4_comb, s9_max_unused;
cmp_swap cs9_2 (rs8_v4, rs8_v5, s9_max_unused, s9_v4_comb);

// pipeline stage 5 (output)
reg [7:0] out_reg;
always @(posedge clk) begin
    if (!reset)       out_reg <= 8'd0;
    else if (en)      out_reg <= s9_v4_comb;
end

assign out_pixel = out_reg;

endmodule