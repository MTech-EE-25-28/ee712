
// image_filter.v
// Selectable 3x3 image filter  AXI4-Stream slave/master interface.
//
// Architecture:
//   ONE shared line-buffer and 3x3 window is owned here.
//   The three raw filter cores (median, sobel, gaussian_core) are all
//   instantiated in parallel.  Each core is enabled/gated by the current
//   flt_type so unused cores are idle (saves power on FPGA).
//
//   Pipeline latency  (1 shared window stage + core stages):
//     Median   : 1 + 6 = 7 cycles  <- MAX_LAT
//     Sobel    : 1 + 4 = 5 cycles  (SOB_PAD  = 2 extra pad stages)
//     Gaussian : 1 + 2 = 3 cycles  (GAUSS_PAD = 4 extra pad stages)
//
//   All three outputs are padded to MAX_LAT = 7 before the output MUX.
//   flt_type is pipelined MAX_LAT stages so the MUX select is always
//   aligned with the data.  Border pixels bypass all cores via a
//   MAX_LAT-deep delay line.
//
// flt_type encoding (hold stable for the entire frame):
//   2'b00  ->  Pass-through (output raw grayscale, no filter applied)
//   2'b01  ->  Sobel    edge detect
//   2'b10  ->  Gaussian blur
//   2'b11  ->  Median   noise reduce
//
// Row/col tracking is done by counting col == WIDTH-1, NOT by tlast.
// PYNQ simple DMA fires tlast once per frame (not per row), so relying
// on tlast for row increments would keep row stuck at 0 and interior
// would never fire, making all output look like plain grayscale.
// tlast still flows through the sideband SR to terminate the DMA transfer.
//
module image_filter #(
    parameter WIDTH  = 640,
    parameter HEIGHT = 480
)(
    input  wire        clk,
    input  wire        reset,        // synchronous, active-low
    input  wire [1:0]  flt_type,     // filter select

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

// Latency parameters
localparam MEDIAN_LAT = 7;   // 1 window + 6 median sort stages
localparam SOBEL_LAT  = 5;   // 1 window + 4 sobel stages
localparam GAUSS_LAT  = 3;   // 1 window + 2 gaussian stages
localparam MAX_LAT    = MEDIAN_LAT;
localparam SOB_PAD    = MAX_LAT - SOBEL_LAT;   // 2
localparam GAUSS_PAD  = MAX_LAT - GAUSS_LAT;   // 4

// Always ready  pipeline never stalls upstream
assign s_axis_tready = 1'b1;

wire        pix_valid = s_axis_tvalid;
wire [7:0]  pixel_in  = s_axis_tdata;
wire        t_last    = s_axis_tlast;
wire        t_start   = s_axis_tuser;

// Shared line buffers and 3x3 window registers
reg [7:0] line_buf_1 [0:WIDTH-1];   // row r-1
reg [7:0] line_buf_2 [0:WIDTH-1];   // row r-2

reg [$clog2(WIDTH)-1:0]  col;
reg [$clog2(HEIGHT)-1:0] row;

reg [7:0] top0, top1, top2;   // row r-2, cols c-2,c-1,c
reg [7:0] mid0, mid1, mid2;   // row r-1, cols c-2,c-1,c
reg [7:0] bot0, bot1, bot2;   // row r,   cols c-2,c-1,c

// interior = full 3x3 window is valid
wire interior = pix_valid && (row >= 2) && (col >= 2);

// Per-filter enable  only the selected filter's core is active
// 00=pass-through (no core active)  01=Sobel  10=Gaussian  11=Median
wire med_en   = interior && (flt_type == 2'b11);
wire sob_en   = interior && (flt_type == 2'b01);
// gaussian_core has no en pin; it runs whenever the window is valid.
// Results from unselected gaussian are discarded by the output MUX.

// Filter core: Median  (6 register stages)
wire [7:0] med_pixel;

median u_median (
    .clk       (clk),
    .reset     (reset),
    .start     (med_en),
    .in_pixel_0(top0), .in_pixel_1(top1), .in_pixel_2(top2),
    .in_pixel_3(mid0), .in_pixel_4(mid1), .in_pixel_5(mid2),
    .in_pixel_6(bot0), .in_pixel_7(bot1), .in_pixel_8(bot2),
    .out_pixel (med_pixel)
);

// Filter core: Sobel  (4 register stages inside one always block)
wire [7:0] sob_pixel;

sobel u_sobel (
    .clk      (clk),
    .reset    (reset),
    .en       (sob_en),
    .p00(top0), .p01(top1), .p02(top2),
    .p10(mid0), .p11(mid1), .p12(mid2),
    .p20(bot0), .p21(bot1), .p22(bot2),
    .out_pixel(sob_pixel)
);

// Filter core: Gaussian  (2 register stages)
wire [7:0] gauss_pixel;

gaussian_core u_gauss (
    .clk       (clk),
    .reset     (reset),
    .in_pixel_0(top0), .in_pixel_1(top1), .in_pixel_2(top2),
    .in_pixel_3(mid0), .in_pixel_4(mid1), .in_pixel_5(mid2),
    .in_pixel_6(bot0), .in_pixel_7(bot1), .in_pixel_8(bot2),
    .out_pixel (gauss_pixel)
);

// Sideband shift registers  track valid/interior/tlast/tuser/pixel
// through MAX_LAT pipeline stages (for border-pixel bypass and output flags)
reg [MAX_LAT-1:0] valid_sr;
reg [MAX_LAT-1:0] interior_sr;
reg [MAX_LAT-1:0] last_sr;
reg [MAX_LAT-1:0] sof_sr;
reg [7:0]         pix_dly [0:MAX_LAT-1];  // raw-pixel border bypass

integer i;
always @(posedge clk) begin
    if (!reset) begin
        valid_sr    <= {MAX_LAT{1'b0}};
        interior_sr <= {MAX_LAT{1'b0}};
        last_sr     <= {MAX_LAT{1'b0}};
        sof_sr      <= {MAX_LAT{1'b0}};
    end else begin
        valid_sr    <= {valid_sr[MAX_LAT-2:0],    pix_valid};
        interior_sr <= {interior_sr[MAX_LAT-2:0], interior};
        last_sr     <= {last_sr[MAX_LAT-2:0],     (pix_valid & t_last)};
        sof_sr      <= {sof_sr[MAX_LAT-2:0],      (pix_valid & t_start)};
    end
    pix_dly[0] <= pixel_in;
    for (i = 1; i < MAX_LAT; i = i + 1)
        pix_dly[i] <= pix_dly[i-1];
end

// Sobel output padding: SOB_PAD = 2 extra register stages to reach MAX_LAT
reg [7:0] sob_pad [0:SOB_PAD-1];

integer si;
always @(posedge clk) begin
    if (!reset) begin
        for (si = 0; si < SOB_PAD; si = si + 1)
            sob_pad[si] <= 8'd0;
    end else begin
        sob_pad[0] <= sob_pixel;
        for (si = 1; si < SOB_PAD; si = si + 1)
            sob_pad[si] <= sob_pad[si-1];
    end
end
wire [7:0] sob_aligned = sob_pad[SOB_PAD-1];

// Gaussian output padding: GAUSS_PAD = 4 extra register stages
reg [7:0] gauss_pad [0:GAUSS_PAD-1];

integer gi;
always @(posedge clk) begin
    if (!reset) begin
        for (gi = 0; gi < GAUSS_PAD; gi = gi + 1)
            gauss_pad[gi] <= 8'd0;
    end else begin
        gauss_pad[0] <= gauss_pixel;
        for (gi = 1; gi < GAUSS_PAD; gi = gi + 1)
            gauss_pad[gi] <= gauss_pad[gi-1];
    end
end
wire [7:0] gauss_aligned = gauss_pad[GAUSS_PAD-1];

// Median is already at MAX_LAT  no padding needed
wire [7:0] med_aligned = med_pixel;

// Pipeline flt_type MAX_LAT stages so the MUX select aligns with data
reg [1:0] flt_sr [0:MAX_LAT-1];

integer fi;
always @(posedge clk) begin
    if (!reset) begin
        for (fi = 0; fi < MAX_LAT; fi = fi + 1)
            flt_sr[fi] <= 2'b11;   // default: median (resets to safe filter)
    end else begin
        flt_sr[0] <= flt_type;
        for (fi = 1; fi < MAX_LAT; fi = fi + 1)
            flt_sr[fi] <= flt_sr[fi-1];
    end
end
wire [1:0] flt_sel = flt_sr[MAX_LAT-1];

// Output MUX  all paths now aligned at MAX_LAT cycles from input.
// 00=pass-through: always output raw pixel (even for interior positions).
// Border pixels use the raw-pixel delay line regardless of filter.
wire [7:0] filt_pixel =
    (flt_sel == 2'b01) ? sob_aligned   :  // Sobel
    (flt_sel == 2'b10) ? gauss_aligned :  // Gaussian
                         med_aligned;     // 2'b11 Median (and unused 2'b00 path)

assign m_axis_tvalid = valid_sr[MAX_LAT-1];
assign m_axis_tdata  = (flt_sel == 2'b00)     ? pix_dly[MAX_LAT-1]      // pass-through
                     : interior_sr[MAX_LAT-1] ? filt_pixel              // filtered interior
                     :                          pix_dly[MAX_LAT-1];     // border bypass
assign m_axis_tlast  = last_sr[MAX_LAT-1];
assign m_axis_tuser  = sof_sr[MAX_LAT-1];

// Shared line buffer update and counter management
integer k;
always @(posedge clk) begin
    if (!reset) begin
        col  <= 0; row  <= 0;
        top0 <= 0; top1 <= 0; top2 <= 0;
        mid0 <= 0; mid1 <= 0; mid2 <= 0;
        bot0 <= 0; bot1 <= 0; bot2 <= 0;
        for (k = 0; k < WIDTH; k = k + 1) begin
            line_buf_1[k] <= 8'd0;
            line_buf_2[k] <= 8'd0;
        end
    end else begin
        if (pix_valid) begin
            // Counter update.
            // Row increments when col reaches WIDTH-1 — NOT on tlast.
            // PYNQ simple DMA fires tlast once per frame (last pixel),
            // so using tlast for row tracking would leave row==0 forever.
            // tuser (SOF) resets both counters if asserted on pixel 0.
            if (t_start) begin
                col <= 1; row <= 0;
            end else if (col == WIDTH - 1) begin
                col <= 0;
                row <= (row == HEIGHT - 1) ? 0 : row + 1'b1;
            end else begin
                col <= col + 1'b1;
            end

            // Shift line buffers at current column position
            line_buf_2[col] <= line_buf_1[col];
            line_buf_1[col] <= pixel_in;

            // Slide the 3x3 window
            top0 <= top1;
            top1 <= top2;
            top2 <= line_buf_2[col];

            mid0 <= mid1;
            mid1 <= mid2;
            mid2 <= line_buf_1[col];

            bot0 <= bot1;
            bot1 <= bot2;
            bot2 <= pixel_in;
        end
    end
end

endmodule