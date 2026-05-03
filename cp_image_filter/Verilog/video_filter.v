// video_filter.v
// AXI4-Stream video filter — simple 1-stage output register.
//
// flt_type:
//   2'b00 / 2'b11 : pass-through (raw RGB word forwarded unchanged)
//   2'b01         : Sobel edge detect  (~5 pixel latency, not aligned — accepted)
//   2'b10         : BT.601 grayscale   ({gray,gray,gray,gray})
//
// Sobel runs on grayscale pixels fed through a 3x3 line-buffer window.
// tlast/tuser pass through the 1-stage skid register and are NOT aligned
// with the Sobel output — this is intentional per design choice.

module video_filter #(
    parameter WIDTH  = 640,
    parameter HEIGHT = 480
)(
    input  wire        aclk,
    input  wire        aresetn,      // active-low synchronous reset
    input  wire [1:0]  flt_type,

    // Slave AXI4-Stream  (from VDMA MM2S)
    input  wire        s_axis_tvalid,
    output wire        s_axis_tready,
    input  wire [31:0] s_axis_tdata,  // { R[31:24], G[23:16], B[15:8], 0[7:0] }
    input  wire [3:0]  s_axis_tkeep,
    input  wire        s_axis_tlast,
    input  wire        s_axis_tuser,  // start-of-frame

    // Master AXI4-Stream  (to VDMA S2MM)
    output reg         m_axis_tvalid,
    input  wire        m_axis_tready,
    output reg  [31:0] m_axis_tdata,
    output wire [3:0]  m_axis_tkeep,  // always 4'b1111
    output reg         m_axis_tlast,
    output reg         m_axis_tuser
);

// BT.601 grayscale
wire [7:0]  pix_R    = s_axis_tdata[31:24];
wire [7:0]  pix_G    = s_axis_tdata[23:16];
wire [7:0]  pix_B    = s_axis_tdata[15:8];
wire [15:0] gray_tmp = (77 * pix_R) + (150 * pix_G) + (29 * pix_B);
wire [7:0]  gray     = gray_tmp[15:8];

// Line buffers and 3x3 window (fed with gray pixels)
// Force BRAM inference to avoid large distributed-RAM MUX chains (timing fix)
(* ram_style = "block" *) reg [7:0] line_buf_1 [0:WIDTH-1];
(* ram_style = "block" *) reg [7:0] line_buf_2 [0:WIDTH-1];

reg [$clog2(WIDTH)-1:0]  col;
reg [$clog2(HEIGHT)-1:0] row;

reg [7:0] top0, top1, top2;
reg [7:0] mid0, mid1, mid2;
reg [7:0] bot0, bot1, bot2;

integer k;
always @(posedge aclk) begin
    if (!aresetn) begin
        col  <= 0; row  <= 0;
        top0 <= 0; top1 <= 0; top2 <= 0;
        mid0 <= 0; mid1 <= 0; mid2 <= 0;
        bot0 <= 0; bot1 <= 0; bot2 <= 0;
        for (k = 0; k < WIDTH; k = k + 1) begin
            line_buf_1[k] <= 8'd0;
            line_buf_2[k] <= 8'd0;
        end
    end else if (s_axis_tvalid) begin
        if (s_axis_tuser) begin
            col <= 1; row <= 0;
        end else if (col == WIDTH - 1) begin
            col <= 0;
            row <= (row == HEIGHT - 1) ? 0 : row + 1'b1;
        end else begin
            col <= col + 1'b1;
        end

        line_buf_2[col] <= line_buf_1[col];
        line_buf_1[col] <= gray;

        top0 <= top1; top1 <= top2; top2 <= line_buf_2[col];
        mid0 <= mid1; mid1 <= mid2; mid2 <= line_buf_1[col];
        bot0 <= bot1; bot1 <= bot2; bot2 <= gray;
    end
end

// Sobel instantiation — always running, en gated on valid interior pixels
wire interior = s_axis_tvalid && (row >= 2) && (col >= 2);

wire [7:0] sob_pixel;

sobel u_sobel (
    .clk      (aclk),
    .reset    (aresetn),
    .en       (interior),
    .p00(top0), .p01(top1), .p02(top2),
    .p10(mid0), .p11(mid1), .p12(mid2),
    .p20(bot0), .p21(bot1), .p22(bot2),
    .out_pixel(sob_pixel)
);

// 1-stage skid register — output mux
assign s_axis_tready = (!m_axis_tvalid) || m_axis_tready;

always @(posedge aclk) begin
    if (!aresetn) begin
        m_axis_tvalid <= 1'b0;
        m_axis_tdata  <= 32'd0;
        m_axis_tlast  <= 1'b0;
        m_axis_tuser  <= 1'b0;
    end else if (s_axis_tready) begin
        m_axis_tvalid <= s_axis_tvalid;
        m_axis_tlast  <= s_axis_tlast;
        m_axis_tuser  <= s_axis_tuser;

        if (flt_type == 2'b00 || flt_type == 2'b11)
            m_axis_tdata <= s_axis_tdata;                          // raw RGB passthrough
        else if (flt_type == 2'b01)
            m_axis_tdata <= {sob_pixel, sob_pixel, sob_pixel, sob_pixel}; // Sobel
        else
            m_axis_tdata <= {gray, gray, gray, gray};              // grayscale
    end
end

assign m_axis_tkeep = 4'b1111;

endmodule