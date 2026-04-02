`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02.04.2026 14:43:49
// Design Name: 
// Module Name: image_filter_sobel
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
module image_filter_sobel (
    input  wire        clk,
    input  wire        reset,        // synchronous, active-low

    // AXI4-Stream slave
    input  wire        s_axis_tvalid,
    output wire        s_axis_tready,
    input  wire [7:0]  s_axis_tdata,
    input  wire        s_axis_tlast,
    input  wire        s_axis_tuser, // start-of-frame

    // AXI4-Stream master
    output wire        m_axis_tvalid,
    input  wire        m_axis_tready,
    output wire [7:0]  m_axis_tdata,
    output wire        m_axis_tlast,
    output wire        m_axis_tuser  // start-of-frame
);

parameter WIDTH  = 225;
parameter HEIGHT = 225;

// Sobel pipeline latency = 3 stages
localparam LATENCY = 3;

// Always ready (no backpressure support)
assign s_axis_tready = 1'b1;

wire        pix_valid = s_axis_tvalid;
wire [7:0]  pixel_in  = s_axis_tdata;
wire        t_last    = s_axis_tlast;
wire        t_start   = s_axis_tuser;

// Line buffers
reg [7:0] in_line_buf_1 [0:WIDTH-1];   // row r-1
reg [7:0] in_line_buf_2 [0:WIDTH-1];   // row r-2

// Counters
reg [$clog2(WIDTH)-1:0]  column_count;
reg [$clog2(HEIGHT)-1:0] row_count;

// 3×3 window regs
reg [7:0] top0, top1, top2;
reg [7:0] mid0, mid1, mid2;
reg [7:0] bot0, bot1, bot2;

// Interior detection
wire interior = pix_valid && (row_count >= 2) && (column_count >= 2);

// Sobel output
wire [7:0] sobel_out;

sobel sobel_calc (
    .clk       (clk),
    .reset     (reset),
    .en        (interior),

    .p00(top0), .p01(top1), .p02(top2),
    .p10(mid0), .p11(mid1), .p12(mid2),
    .p20(bot0), .p21(bot1), .p22(bot2),

    .out_pixel (sobel_out)
);

// Sideband delay shift regs
reg [LATENCY-1:0] valid_sr;
reg [LATENCY-1:0] interior_sr;
reg [LATENCY-1:0] last_sr;
reg [LATENCY-1:0] sof_sr;

// Pixel delay for border bypass
reg [7:0] pixel_dly [0:LATENCY-1];

integer i;

// Delay pipeline
always @(posedge clk) begin
    if (!reset) begin
        valid_sr    <= 0;
        interior_sr <= 0;
        last_sr     <= 0;
        sof_sr      <= 0;

        for (i = 0; i < LATENCY; i = i + 1)
            pixel_dly[i] <= 0;
    end
    else begin
        valid_sr    <= {valid_sr[LATENCY-2:0],    pix_valid};
        interior_sr <= {interior_sr[LATENCY-2:0], interior};
        last_sr     <= {last_sr[LATENCY-2:0],     (pix_valid & t_last)};
        sof_sr      <= {sof_sr[LATENCY-2:0],      (pix_valid & t_start)};

        pixel_dly[0] <= pixel_in;
        for (i = 1; i < LATENCY; i = i + 1)
            pixel_dly[i] <= pixel_dly[i-1];
    end
end

// Outputs
assign m_axis_tvalid = valid_sr[LATENCY-1];
assign m_axis_tdata  = interior_sr[LATENCY-1] ? sobel_out : pixel_dly[LATENCY-1];
assign m_axis_tlast  = last_sr[LATENCY-1];
assign m_axis_tuser  = sof_sr[LATENCY-1];

// Window update + counters
integer k;

always @(posedge clk) begin
    if (!reset) begin
        column_count <= 0;
        row_count    <= 0;

        top0 <= 0; top1 <= 0; top2 <= 0;
        mid0 <= 0; mid1 <= 0; mid2 <= 0;
        bot0 <= 0; bot1 <= 0; bot2 <= 0;

        // IMPORTANT: Initialize line buffers to avoid XX in simulation
        for (k = 0; k < WIDTH; k = k + 1) begin
            in_line_buf_1[k] <= 8'd0;
            in_line_buf_2[k] <= 8'd0;
        end
    end
    else if (pix_valid) begin

        // Counter management
        if (t_start) begin
            column_count <= 0;
            row_count    <= 0;
        end
        else if (t_last) begin
            column_count <= 0;
            row_count    <= row_count + 1'b1;
        end
        else begin
            column_count <= column_count + 1'b1;
        end

        // Line buffer update
        in_line_buf_2[column_count] <= in_line_buf_1[column_count];
        in_line_buf_1[column_count] <= pixel_in;

        // Slide window
        top0 <= top1;
        top1 <= top2;
        top2 <= in_line_buf_2[column_count];

        mid0 <= mid1;
        mid1 <= mid2;
        mid2 <= in_line_buf_1[column_count];

        bot0 <= bot1;
        bot1 <= bot2;
        bot2 <= pixel_in;
    end
end

endmodule

