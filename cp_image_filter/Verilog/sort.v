
// 9-element pipelined odd-even transposition sort.
// Pipeline depth : 10 cycles (1 input reg + 9 sort stages).
// Output         : median = sorted position [4] (0-indexed).
// Reset          : synchronous, active-high (rst).
//
// cmp_swap port order: (a, b, max, min)
//   after swap: lower-index position receives min, higher receives max
//   ascending sort.
module sort (
    input  wire        clk, rst, start,
    input  wire [7:0]  in_pixel_0, in_pixel_1, in_pixel_2,
    input  wire [7:0]  in_pixel_3, in_pixel_4, in_pixel_5,
    input  wire [7:0]  in_pixel_6, in_pixel_7, in_pixel_8,
    output wire [7:0]  out_pixel
);

// Stage 0 : Input Registration
reg [7:0] s0_v0, s0_v1, s0_v2, s0_v3, s0_v4, s0_v5, s0_v6, s0_v7, s0_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s0_v0 <= 8'd0; s0_v1 <= 8'd0; s0_v2 <= 8'd0;
        s0_v3 <= 8'd0; s0_v4 <= 8'd0; s0_v5 <= 8'd0;
        s0_v6 <= 8'd0; s0_v7 <= 8'd0; s0_v8 <= 8'd0;
    end else begin
        s0_v0 <= in_pixel_0; s0_v1 <= in_pixel_1; s0_v2 <= in_pixel_2;
        s0_v3 <= in_pixel_3; s0_v4 <= in_pixel_4; s0_v5 <= in_pixel_5;
        s0_v6 <= in_pixel_6; s0_v7 <= in_pixel_7; s0_v8 <= in_pixel_8;
    end
end

// Stage 1 : Even — compare (0,1) (2,3) (4,5) (6,7)  pass 8
wire [7:0] s1_c0_max, s1_c0_min;
wire [7:0] s1_c1_max, s1_c1_min;
wire [7:0] s1_c2_max, s1_c2_min;
wire [7:0] s1_c3_max, s1_c3_min;

cmp_swap cs1_0 (s0_v0, s0_v1, s1_c0_max, s1_c0_min);
cmp_swap cs1_1 (s0_v2, s0_v3, s1_c1_max, s1_c1_min);
cmp_swap cs1_2 (s0_v4, s0_v5, s1_c2_max, s1_c2_min);
cmp_swap cs1_3 (s0_v6, s0_v7, s1_c3_max, s1_c3_min);

reg [7:0] s1_v0, s1_v1, s1_v2, s1_v3, s1_v4, s1_v5, s1_v6, s1_v7, s1_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s1_v0 <= 8'd0; s1_v1 <= 8'd0; s1_v2 <= 8'd0;
        s1_v3 <= 8'd0; s1_v4 <= 8'd0; s1_v5 <= 8'd0;
        s1_v6 <= 8'd0; s1_v7 <= 8'd0; s1_v8 <= 8'd0;
    end else begin
        s1_v0 <= s1_c0_min;  s1_v1 <= s1_c0_max;  // pair (0,1)
        s1_v2 <= s1_c1_min;  s1_v3 <= s1_c1_max;  // pair (2,3)
        s1_v4 <= s1_c2_min;  s1_v5 <= s1_c2_max;  // pair (4,5)
        s1_v6 <= s1_c3_min;  s1_v7 <= s1_c3_max;  // pair (6,7)
        s1_v8 <= s0_v8;                            // pass 8
    end
end

// Stage 2 : Odd  — pass 0; compare (1,2) (3,4) (5,6) (7,8)
wire [7:0] s2_c0_max, s2_c0_min;
wire [7:0] s2_c1_max, s2_c1_min;
wire [7:0] s2_c2_max, s2_c2_min;
wire [7:0] s2_c3_max, s2_c3_min;

cmp_swap cs2_0 (s1_v1, s1_v2, s2_c0_max, s2_c0_min);
cmp_swap cs2_1 (s1_v3, s1_v4, s2_c1_max, s2_c1_min);
cmp_swap cs2_2 (s1_v5, s1_v6, s2_c2_max, s2_c2_min);
cmp_swap cs2_3 (s1_v7, s1_v8, s2_c3_max, s2_c3_min);

reg [7:0] s2_v0, s2_v1, s2_v2, s2_v3, s2_v4, s2_v5, s2_v6, s2_v7, s2_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s2_v0 <= 8'd0; s2_v1 <= 8'd0; s2_v2 <= 8'd0;
        s2_v3 <= 8'd0; s2_v4 <= 8'd0; s2_v5 <= 8'd0;
        s2_v6 <= 8'd0; s2_v7 <= 8'd0; s2_v8 <= 8'd0;
    end else begin
        s2_v0 <= s1_v0;                            // pass 0
        s2_v1 <= s2_c0_min;  s2_v2 <= s2_c0_max;  // pair (1,2)
        s2_v3 <= s2_c1_min;  s2_v4 <= s2_c1_max;  // pair (3,4)
        s2_v5 <= s2_c2_min;  s2_v6 <= s2_c2_max;  // pair (5,6)
        s2_v7 <= s2_c3_min;  s2_v8 <= s2_c3_max;  // pair (7,8)
    end
end

// Stage 3 : Even — compare (0,1) (2,3) (4,5) (6,7)  pass 8
wire [7:0] s3_c0_max, s3_c0_min;
wire [7:0] s3_c1_max, s3_c1_min;
wire [7:0] s3_c2_max, s3_c2_min;
wire [7:0] s3_c3_max, s3_c3_min;

cmp_swap cs3_0 (s2_v0, s2_v1, s3_c0_max, s3_c0_min);
cmp_swap cs3_1 (s2_v2, s2_v3, s3_c1_max, s3_c1_min);
cmp_swap cs3_2 (s2_v4, s2_v5, s3_c2_max, s3_c2_min);
cmp_swap cs3_3 (s2_v6, s2_v7, s3_c3_max, s3_c3_min);

reg [7:0] s3_v0, s3_v1, s3_v2, s3_v3, s3_v4, s3_v5, s3_v6, s3_v7, s3_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s3_v0 <= 8'd0; s3_v1 <= 8'd0; s3_v2 <= 8'd0;
        s3_v3 <= 8'd0; s3_v4 <= 8'd0; s3_v5 <= 8'd0;
        s3_v6 <= 8'd0; s3_v7 <= 8'd0; s3_v8 <= 8'd0;
    end else begin
        s3_v0 <= s3_c0_min;  s3_v1 <= s3_c0_max;  // pair (0,1)
        s3_v2 <= s3_c1_min;  s3_v3 <= s3_c1_max;  // pair (2,3)
        s3_v4 <= s3_c2_min;  s3_v5 <= s3_c2_max;  // pair (4,5)
        s3_v6 <= s3_c3_min;  s3_v7 <= s3_c3_max;  // pair (6,7)
        s3_v8 <= s2_v8;                            // pass 8
    end
end

// Stage 4 : Odd  — pass 0; compare (1,2) (3,4) (5,6) (7,8)
wire [7:0] s4_c0_max, s4_c0_min;
wire [7:0] s4_c1_max, s4_c1_min;
wire [7:0] s4_c2_max, s4_c2_min;
wire [7:0] s4_c3_max, s4_c3_min;

cmp_swap cs4_0 (s3_v1, s3_v2, s4_c0_max, s4_c0_min);
cmp_swap cs4_1 (s3_v3, s3_v4, s4_c1_max, s4_c1_min);
cmp_swap cs4_2 (s3_v5, s3_v6, s4_c2_max, s4_c2_min);
cmp_swap cs4_3 (s3_v7, s3_v8, s4_c3_max, s4_c3_min);

reg [7:0] s4_v0, s4_v1, s4_v2, s4_v3, s4_v4, s4_v5, s4_v6, s4_v7, s4_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s4_v0 <= 8'd0; s4_v1 <= 8'd0; s4_v2 <= 8'd0;
        s4_v3 <= 8'd0; s4_v4 <= 8'd0; s4_v5 <= 8'd0;
        s4_v6 <= 8'd0; s4_v7 <= 8'd0; s4_v8 <= 8'd0;
    end else begin
        s4_v0 <= s3_v0;                            // pass 0
        s4_v1 <= s4_c0_min;  s4_v2 <= s4_c0_max;  // pair (1,2)
        s4_v3 <= s4_c1_min;  s4_v4 <= s4_c1_max;  // pair (3,4)
        s4_v5 <= s4_c2_min;  s4_v6 <= s4_c2_max;  // pair (5,6)
        s4_v7 <= s4_c3_min;  s4_v8 <= s4_c3_max;  // pair (7,8)
    end
end

// Stage 5 : Even — compare (0,1) (2,3) (4,5) (6,7)  pass 8
wire [7:0] s5_c0_max, s5_c0_min;
wire [7:0] s5_c1_max, s5_c1_min;
wire [7:0] s5_c2_max, s5_c2_min;
wire [7:0] s5_c3_max, s5_c3_min;

cmp_swap cs5_0 (s4_v0, s4_v1, s5_c0_max, s5_c0_min);
cmp_swap cs5_1 (s4_v2, s4_v3, s5_c1_max, s5_c1_min);
cmp_swap cs5_2 (s4_v4, s4_v5, s5_c2_max, s5_c2_min);
cmp_swap cs5_3 (s4_v6, s4_v7, s5_c3_max, s5_c3_min);

reg [7:0] s5_v0, s5_v1, s5_v2, s5_v3, s5_v4, s5_v5, s5_v6, s5_v7, s5_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s5_v0 <= 8'd0; s5_v1 <= 8'd0; s5_v2 <= 8'd0;
        s5_v3 <= 8'd0; s5_v4 <= 8'd0; s5_v5 <= 8'd0;
        s5_v6 <= 8'd0; s5_v7 <= 8'd0; s5_v8 <= 8'd0;
    end else begin
        s5_v0 <= s5_c0_min;  s5_v1 <= s5_c0_max;  // pair (0,1)
        s5_v2 <= s5_c1_min;  s5_v3 <= s5_c1_max;  // pair (2,3)
        s5_v4 <= s5_c2_min;  s5_v5 <= s5_c2_max;  // pair (4,5)
        s5_v6 <= s5_c3_min;  s5_v7 <= s5_c3_max;  // pair (6,7)
        s5_v8 <= s4_v8;                            // pass 8
    end
end

// Stage 6 : Odd  — pass 0; compare (1,2) (3,4) (5,6) (7,8)
wire [7:0] s6_c0_max, s6_c0_min;
wire [7:0] s6_c1_max, s6_c1_min;
wire [7:0] s6_c2_max, s6_c2_min;
wire [7:0] s6_c3_max, s6_c3_min;

cmp_swap cs6_0 (s5_v1, s5_v2, s6_c0_max, s6_c0_min);
cmp_swap cs6_1 (s5_v3, s5_v4, s6_c1_max, s6_c1_min);
cmp_swap cs6_2 (s5_v5, s5_v6, s6_c2_max, s6_c2_min);
cmp_swap cs6_3 (s5_v7, s5_v8, s6_c3_max, s6_c3_min);

reg [7:0] s6_v0, s6_v1, s6_v2, s6_v3, s6_v4, s6_v5, s6_v6, s6_v7, s6_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s6_v0 <= 8'd0; s6_v1 <= 8'd0; s6_v2 <= 8'd0;
        s6_v3 <= 8'd0; s6_v4 <= 8'd0; s6_v5 <= 8'd0;
        s6_v6 <= 8'd0; s6_v7 <= 8'd0; s6_v8 <= 8'd0;
    end else begin
        s6_v0 <= s5_v0;                            // pass 0
        s6_v1 <= s6_c0_min;  s6_v2 <= s6_c0_max;  // pair (1,2)
        s6_v3 <= s6_c1_min;  s6_v4 <= s6_c1_max;  // pair (3,4)
        s6_v5 <= s6_c2_min;  s6_v6 <= s6_c2_max;  // pair (5,6)
        s6_v7 <= s6_c3_min;  s6_v8 <= s6_c3_max;  // pair (7,8)
    end
end

// Stage 7 : Even — compare (0,1) (2,3) (4,5) (6,7)  pass 8
wire [7:0] s7_c0_max, s7_c0_min;
wire [7:0] s7_c1_max, s7_c1_min;
wire [7:0] s7_c2_max, s7_c2_min;
wire [7:0] s7_c3_max, s7_c3_min;

cmp_swap cs7_0 (s6_v0, s6_v1, s7_c0_max, s7_c0_min);
cmp_swap cs7_1 (s6_v2, s6_v3, s7_c1_max, s7_c1_min);
cmp_swap cs7_2 (s6_v4, s6_v5, s7_c2_max, s7_c2_min);
cmp_swap cs7_3 (s6_v6, s6_v7, s7_c3_max, s7_c3_min);

reg [7:0] s7_v0, s7_v1, s7_v2, s7_v3, s7_v4, s7_v5, s7_v6, s7_v7, s7_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s7_v0 <= 8'd0; s7_v1 <= 8'd0; s7_v2 <= 8'd0;
        s7_v3 <= 8'd0; s7_v4 <= 8'd0; s7_v5 <= 8'd0;
        s7_v6 <= 8'd0; s7_v7 <= 8'd0; s7_v8 <= 8'd0;
    end else begin
        s7_v0 <= s7_c0_min;  s7_v1 <= s7_c0_max;  // pair (0,1)
        s7_v2 <= s7_c1_min;  s7_v3 <= s7_c1_max;  // pair (2,3)
        s7_v4 <= s7_c2_min;  s7_v5 <= s7_c2_max;  // pair (4,5)
        s7_v6 <= s7_c3_min;  s7_v7 <= s7_c3_max;  // pair (6,7)
        s7_v8 <= s6_v8;                            // pass 8
    end
end

// Stage 8 : Odd  — pass 0; compare (1,2) (3,4) (5,6) (7,8)
wire [7:0] s8_c0_max, s8_c0_min;
wire [7:0] s8_c1_max, s8_c1_min;
wire [7:0] s8_c2_max, s8_c2_min;
wire [7:0] s8_c3_max, s8_c3_min;

cmp_swap cs8_0 (s7_v1, s7_v2, s8_c0_max, s8_c0_min);
cmp_swap cs8_1 (s7_v3, s7_v4, s8_c1_max, s8_c1_min);
cmp_swap cs8_2 (s7_v5, s7_v6, s8_c2_max, s8_c2_min);
cmp_swap cs8_3 (s7_v7, s7_v8, s8_c3_max, s8_c3_min);

reg [7:0] s8_v0, s8_v1, s8_v2, s8_v3, s8_v4, s8_v5, s8_v6, s8_v7, s8_v8;

always @(posedge clk) begin
    if (rst || !start) begin
        s8_v0 <= 8'd0; s8_v1 <= 8'd0; s8_v2 <= 8'd0;
        s8_v3 <= 8'd0; s8_v4 <= 8'd0; s8_v5 <= 8'd0;
        s8_v6 <= 8'd0; s8_v7 <= 8'd0; s8_v8 <= 8'd0;
    end else begin
        s8_v0 <= s7_v0;                            // pass 0
        s8_v1 <= s8_c0_min;  s8_v2 <= s8_c0_max;  // pair (1,2)
        s8_v3 <= s8_c1_min;  s8_v4 <= s8_c1_max;  // pair (3,4)
        s8_v5 <= s8_c2_min;  s8_v6 <= s8_c2_max;  // pair (5,6)
        s8_v7 <= s8_c3_min;  s8_v8 <= s8_c3_max;  // pair (7,8)
    end
end

// Stage 9 : Even — compare (0,1) (2,3) (4,5) (6,7)  pass 8
//           Only pair (4,5) is needed: median = min(s8_v4, s8_v5)
wire [7:0] s9_c2_max, s9_c2_min;

cmp_swap cs9_2 (s8_v4, s8_v5, s9_c2_max, s9_c2_min);

reg [7:0] s9_v4;

always @(posedge clk) begin
    if (rst) s9_v4 <= 8'd0;
    else     s9_v4 <= s9_c2_min;  // position 4 = median
end

assign out_pixel = s9_v4;

endmodule