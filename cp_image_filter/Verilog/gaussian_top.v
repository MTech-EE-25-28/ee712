// =============================================================================
// gaussian_top.v
// =============================================================================
// 3×3 Gaussian Blur Filter using AXI4-Stream Interface
//
// This module implements a real-time image filtering system using a
// streaming architecture. It accepts pixel data via AXI4-Stream,
// constructs a 3×3 window using line buffers, applies Gaussian filtering,
// and outputs the processed pixels.
//
// ----------------------------------------------------------------------------
// AXI4-Stream Slave Interface (Input)
// ----------------------------------------------------------------------------
// s_axis_tdata   : 8-bit input pixel (grayscale)
// s_axis_tvalid  : indicates valid input pixel
// s_axis_tready  : module ready to accept data (always HIGH here)
// s_axis_tlast   : indicates end-of-line (last pixel of a row)
//
// ----------------------------------------------------------------------------
// AXI4-Stream Master Interface (Output)
// ----------------------------------------------------------------------------
// m_axis_tdata   : filtered output pixel
// m_axis_tvalid  : output data valid
// m_axis_tready  : downstream ready signal
// m_axis_tlast   : end-of-line for output stream
//
// ----------------------------------------------------------------------------
// Architecture Overview
// ----------------------------------------------------------------------------
// 1. Line Buffers:
//    - Store previous two rows of pixels
//    - Required for forming 3×3 window
//
// 2. Sliding Window:
//    - 9 registers forming a 3×3 neighborhood:
//        top row    : top0, top1, top2
//        middle row : mid0, mid1, mid2
//        bottom row : bot0, bot1, bot2
//
// 3. Gaussian Core:
//    - Performs weighted convolution
//    - Latency = 2 cycles
//
// 4. Pipeline Alignment:
//    - Shift registers align control signals with data
//    - Pixel delay line aligns border pixels
//
// 5. Border Handling:
//    - For edges (first 2 rows/cols), output = input pixel
//
// ----------------------------------------------------------------------------
// Pipeline Latency
// ----------------------------------------------------------------------------
// Cycle 0 : Window update
// Cycle 1-2 : Gaussian computation
// Total latency = 3 cycles
//
// ----------------------------------------------------------------------------
// Reset
// ----------------------------------------------------------------------------
// Active LOW synchronous reset (aresetn)
// Matches AXI convention
//
// ----------------------------------------------------------------------------
// Parameters
// ----------------------------------------------------------------------------
// IMG_WIDTH   : image width (default 1280)
// IMG_HEIGHT  : image height (default 720)
// DATA_WIDTH  : pixel width (default 8 bits)
// =============================================================================
`timescale 1ns / 1ps

module gaussian_top #(
    parameter IMG_WIDTH  = 1280,
    parameter IMG_HEIGHT = 720,
    parameter DATA_WIDTH = 8
)(
    input  wire                  aclk,
    input  wire                  aresetn,

    // AXI4-Stream slave
    input  wire [DATA_WIDTH-1:0] s_axis_tdata,
    input  wire                  s_axis_tvalid,
    output wire                  s_axis_tready,
    input  wire                  s_axis_tlast,

    // AXI4-Stream master
    output wire [DATA_WIDTH-1:0] m_axis_tdata,
    output wire                  m_axis_tvalid,
    input  wire                  m_axis_tready,
    output wire                  m_axis_tlast
);

// Internal pipeline latency (window + gaussian_core)
localparam LATENCY = 3;

// Always ready to accept input data (no backpressure handling)
assign s_axis_tready = 1'b1;

// Internal aliases for readability
wire                  pix_valid = s_axis_tvalid;
wire [DATA_WIDTH-1:0] pixel_in  = s_axis_tdata;
wire                  t_last    = s_axis_tlast;

// Line buffers store previous rows for window formation
// in_line_buf_1 → previous row
// in_line_buf_2 → row before that
reg [DATA_WIDTH-1:0] in_line_buf_1 [0:IMG_WIDTH-1];
reg [DATA_WIDTH-1:0] in_line_buf_2 [0:IMG_WIDTH-1];

// Track pixel position in image
reg [$clog2(IMG_WIDTH)-1:0]  col_count;
reg [$clog2(IMG_HEIGHT)-1:0] row_count;

// Sliding window registers (3×3 neighborhood)
reg [DATA_WIDTH-1:0] top0, top1, top2;
reg [DATA_WIDTH-1:0] mid0, mid1, mid2;
reg [DATA_WIDTH-1:0] bot0, bot1, bot2;

// Valid only when full 3×3 window is available
wire interior = pix_valid && (row_count >= 2) && (col_count >= 2);


wire [DATA_WIDTH-1:0] gauss_out;

// Instantiate Gaussian filter core
// Performs convolution on 3×3 window
gaussian_core u_gauss (
    .clk       (aclk),
    .reset     (aresetn),
    .in_pixel_0(top0), .in_pixel_1(top1), .in_pixel_2(top2),
    .in_pixel_3(mid0), .in_pixel_4(mid1), .in_pixel_5(mid2),
    .in_pixel_6(bot0), .in_pixel_7(bot1), .in_pixel_8(bot2),
    .out_pixel (gauss_out)
);

// Delay control signals to match pipeline latency
reg [LATENCY-1:0] valid_sr;
reg [LATENCY-1:0] interior_sr;
reg [LATENCY-1:0] last_sr;

// Delay input pixel for border handling
reg [DATA_WIDTH-1:0] pixel_dly [0:LATENCY-1];

integer i;

// Shift registers align data and control signals
// Ensures correct output timing
always @(posedge aclk) begin
    if (!aresetn) begin
        valid_sr    <= 0;
        interior_sr <= 0;
        last_sr     <= 0;

        for (i = 0; i < LATENCY; i = i + 1)
            pixel_dly[i] <= 0;
    end else begin
        valid_sr    <= {valid_sr[LATENCY-2:0], pix_valid};
        interior_sr <= {interior_sr[LATENCY-2:0], interior};
        last_sr     <= {last_sr[LATENCY-2:0], (pix_valid & t_last)};

        pixel_dly[0] <= pixel_in;
        for (i = 1; i < LATENCY; i = i + 1)
            pixel_dly[i] <= pixel_dly[i-1];
    end
end

// Registered outputs improve timing
reg [DATA_WIDTH-1:0] m_data_reg;
reg                  m_valid_reg;
reg                  m_last_reg;

// If pixel is interior → use filtered output
// Else → pass original pixel (border handling)
always @(posedge aclk) begin
    if (!aresetn) begin
        m_data_reg  <= 0;
        m_valid_reg <= 0;
        m_last_reg  <= 0;
    end else if (m_axis_tready) begin
        m_data_reg  <= interior_sr[LATENCY-1] ? gauss_out : pixel_dly[LATENCY-1];
        m_valid_reg <= valid_sr[LATENCY-1];
        m_last_reg  <= last_sr[LATENCY-1];
    end
end

assign m_axis_tdata  = m_data_reg;
assign m_axis_tvalid = m_valid_reg;
assign m_axis_tlast  = m_last_reg;

// Main processing block:
// - updates counters
// - updates line buffers
// - shifts window
always @(posedge aclk) begin
    if (!aresetn) begin
        col_count <= 0;
        row_count <= 0;

        top0 <= 0; top1 <= 0; top2 <= 0;
        mid0 <= 0; mid1 <= 0; mid2 <= 0;
        bot0 <= 0; bot1 <= 0; bot2 <= 0;

    end else if (pix_valid) begin

        // Counters
        // Update column and row counters
        // Reset column at end-of-line
        if (t_last) begin
            col_count <= 0;
            row_count <= (row_count == IMG_HEIGHT - 1) ? 0 : row_count + 1;
        end else begin
            col_count <= col_count + 1;
        end

        // Line buffers
        // Shift rows:
        // current → buffer1
        // buffer1 → buffer2
        in_line_buf_2[col_count] <= in_line_buf_1[col_count];
        in_line_buf_1[col_count] <= pixel_in;

        // Window shift
        // Shift window horizontally
// Load new pixels from buffers
        top0 <= top1;
        top1 <= top2;
        top2 <= in_line_buf_2[col_count];

        mid0 <= mid1;
        mid1 <= mid2;
        mid2 <= in_line_buf_1[col_count];

        bot0 <= bot1;
        bot1 <= bot2;
        bot2 <= pixel_in;
    end
end

endmodule
