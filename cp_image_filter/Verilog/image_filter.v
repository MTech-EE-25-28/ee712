
// module image_filter.v
// 3×3 median filter with AXI4-Stream slave input and master output.
//
// AXI4-Stream slave (input from AXI DMA):
//   s_axis_tvalid  — upstream data valid
//   s_axis_tready  — this module always ready (always 1); no stall support
//   s_axis_tdata   — 8-bit grayscale pixel, one pixel per beat
//   s_axis_tlast   — end-of-line (last pixel in a row)
//   s_axis_tuser   — start-of-frame (asserted on very first pixel of a frame)
//
// AXI4-Stream master (output to downstream):
//   m_axis_tvalid  — output pixel valid
//   m_axis_tready  — downstream ready (backpressure input, currently ignored)
//   m_axis_tdata   — 8-bit filtered pixel
//   m_axis_tlast   — end-of-line on output stream
//   m_axis_tuser   — start-of-frame on output stream
//
// Line buffers hold the two previous rows so that once row >= 2 we always
// have three consecutive rows available for the 3×3 window.
//
// Pipeline latency:
//   Cycle 0  : window registers updated (1 stage)
//   Cycles 1–6: median odd-even transposition sort (6 register stages)
//   Total = 7 cycles from pixel accepted to pixel out
//
// valid_sr, interior_sr, last_sr, sof_sr are all 7-bit shift registers.
// pixel_dly is a 7-stage delay line for border-pixel bypass.
//
module image_filter (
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

parameter WIDTH  = 1280;
parameter HEIGHT = 720;

// Total pipeline depth (window stage + median stages)
localparam LATENCY = 7;

// This filter always accepts data — no stall support in the pipeline
assign s_axis_tready = 1'b1;

// Internal convenience aliases
wire        pix_valid = s_axis_tvalid;
wire [7:0]  pixel_in  = s_axis_tdata;
wire        t_last    = s_axis_tlast;
wire        t_start   = s_axis_tuser;

// Line buffers  (two full rows)
reg [7:0] in_line_buf_1 [0:WIDTH-1];   // row  r-1
reg [7:0] in_line_buf_2 [0:WIDTH-1];   // row  r-2

// Counters
reg [$clog2(WIDTH)-1:0]  column_count;
reg [$clog2(HEIGHT)-1:0] row_count;

// 3×3 window registers  (updated every valid cycle)
// Row order: top=row-2, mid=row-1, bot=current row
reg [7:0] top0, top1, top2;   // columns c-2, c-1, c  of row r-2
reg [7:0] mid0, mid1, mid2;   // columns c-2, c-1, c  of row r-1
reg [7:0] bot0, bot1, bot2;   // columns c-2, c-1, c  of current row

// Interior flag: row >= 2 AND col >= 2 → full 3×3 window is available.
// Non-interior pixels are border pixels passed through unchanged.
wire interior = pix_valid && (row_count >= 2) && (column_count >= 2);

// median instance
wire [7:0] median_out;

median m_filter (
    .clk       (clk),
    .reset     (reset),
    .start     (interior),           // start not used internally; kept for interface
    .in_pixel_0(top0), .in_pixel_1(top1), .in_pixel_2(top2),
    .in_pixel_3(mid0), .in_pixel_4(mid1), .in_pixel_5(mid2),
    .in_pixel_6(bot0), .in_pixel_7(bot1), .in_pixel_8(bot2),
    .out_pixel (median_out)
);

// LATENCY-bit shift registers for sideband signals
// Bit 0 = oldest (output side), bit LATENCY-1 = newest (input side).
// We shift in at MSB and read from LSB.
reg [LATENCY-1:0] valid_sr;
reg [LATENCY-1:0] interior_sr;
reg [LATENCY-1:0] last_sr;
reg [LATENCY-1:0] sof_sr;

// LATENCY-stage pixel delay line for border-pixel bypass
reg [7:0] pixel_dly [0:LATENCY-1];

integer i;
always @(posedge clk) begin
    if (!reset) begin
        valid_sr    <= {LATENCY{1'b0}};
        interior_sr <= {LATENCY{1'b0}};
        last_sr     <= {LATENCY{1'b0}};
        sof_sr      <= {LATENCY{1'b0}};
    end else begin
        valid_sr    <= {valid_sr[LATENCY-2:0],    pix_valid};
        interior_sr <= {interior_sr[LATENCY-2:0], interior};
        last_sr     <= {last_sr[LATENCY-2:0],     (pix_valid & t_last)};
        sof_sr      <= {sof_sr[LATENCY-2:0],      (pix_valid & t_start)};
    end
    // pixel delay line: shift regardless of reset (reset clears valid so
    // stale pixels are gated out by valid_sr)
    pixel_dly[0] <= pixel_in;
    for (i = 1; i < LATENCY; i = i + 1)
        pixel_dly[i] <= pixel_dly[i-1];
end

// AXI-S master outputs
assign m_axis_tvalid = valid_sr[LATENCY-1];
assign m_axis_tdata  = interior_sr[LATENCY-1] ? median_out : pixel_dly[LATENCY-1];
assign m_axis_tlast  = last_sr[LATENCY-1];
assign m_axis_tuser  = sof_sr[LATENCY-1];

// Main datapath — window update and counter management
always @(posedge clk) begin
    if (!reset) begin
        column_count <= 0;
        row_count    <= 0;
        top0 <= 0; top1 <= 0; top2 <= 0;
        mid0 <= 0; mid1 <= 0; mid2 <= 0;
        bot0 <= 0; bot1 <= 0; bot2 <= 0;
    end else begin
        if (pix_valid) begin
            // t_start resets counters at pixel 0 of each new frame,
            // enabling back-to-back frame streaming without asserting reset.
            if (t_start) begin
                column_count <= 1;   // pixel 0 of row 0 is being processed now
                row_count    <= 0;
            end else if (t_last) begin
                column_count <= 0;
                row_count    <= row_count + 1'b1;
            end else begin
                column_count <= column_count + 1'b1;
            end

            // shift line buffers (write current pixel into buf1,
            // old buf1 into buf2, at current column position)
            in_line_buf_2[column_count] <= in_line_buf_1[column_count];
            in_line_buf_1[column_count] <= pixel_in;

            // slide the 3×3 window
            // top row  (row r-2) comes from buf2
            top0 <= top1;
            top1 <= top2;
            top2 <= in_line_buf_2[column_count];
            // middle row (row r-1) comes from buf1 *before* the write above
            mid0 <= mid1;
            mid1 <= mid2;
            mid2 <= in_line_buf_1[column_count];
            // bottom row (current row) is the incoming pixel
            bot0 <= bot1;
            bot1 <= bot2;
            bot2 <= pixel_in;
        end
    end
end

endmodule