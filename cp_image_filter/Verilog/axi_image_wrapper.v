// axi_image_wrapper.v
// Top-level AXI4-Stream wrapper for the 3×3 median image filter.
//
// Data path:
//   s01 slave (32-bit RGB) → RGB-to-gray → image_filter (8-bit AXI-S) → output reg → m00 master (32-bit gray)
//
// Pixel packing on slave input  : { R[31:24], G[23:16], B[15:8], 8'h00 }
// Pixel packing on master output: { 24'h0, gray[7:0] }
//
// image_filter always asserts s_axis_tready = 1, so s01_axis_tready is
// always 1 — the pipeline never stalls the upstream DMA.
// An output register slice decouples image_filter's m_axis_* from the
// downstream DMA's m00_axis_tready backpressure.
//
// s01_axis_tuser = start-of-frame (SOF): must be asserted on the first
// pixel of every frame so image_filter resets its row/column counters.
// Without SOF, multi-frame back-to-back streaming will produce wrong results.
module axi_image_wrapper #(
    parameter integer C_S01_AXIS_TDATA_WIDTH = 32,
    parameter integer C_M00_AXIS_TDATA_WIDTH = 32,
    parameter integer WIDTH  = 1280,
    parameter integer HEIGHT = 720
)(
    input  wire s01_axis_aclk,
    input  wire s01_axis_aresetn,   // active-low synchronous reset

    // Slave AXI4-Stream (input from AXI DMA, 32-bit RGB pixels)
    output wire        s01_axis_tready,
    input  wire [31:0] s01_axis_tdata,
    input  wire        s01_axis_tlast,
    input  wire        s01_axis_tvalid,
    input  wire        s01_axis_tuser,  // start-of-frame

    // Master AXI4-Stream (output to AXI DMA, 32-bit gray pixels)
    output wire        m00_axis_tvalid,
    output wire [31:0] m00_axis_tdata,
    output wire        m00_axis_tlast,
    output wire        m00_axis_tuser,  // start-of-frame
    input  wire        m00_axis_tready
);

// -----------------------------------------------------------------------
// RGB → Grayscale  (BT.601 integer approximation, coefficients sum to 256)
//   gray ≈ (77·R + 150·G + 29·B) >> 8
// -----------------------------------------------------------------------
wire [7:0]  pix_R = s01_axis_tdata[31:24];
wire [7:0]  pix_G = s01_axis_tdata[23:16];
wire [7:0]  pix_B = s01_axis_tdata[15:8];

wire [15:0] gray_temp = (77 * pix_R) + (150 * pix_G) + (29 * pix_B);
wire [7:0]  gray      = gray_temp[15:8];   // >> 8

// -----------------------------------------------------------------------
// image_filter AXI4-Stream master outputs (8-bit filtered pixel)
// -----------------------------------------------------------------------
wire        filt_tvalid;
wire        filt_tready;   // driven back into image_filter
wire [7:0]  filt_tdata;
wire        filt_tlast;
wire        filt_tuser;

// -----------------------------------------------------------------------
// image_filter instantiation
// Slave input  : gray pixel from RGB→gray conversion above
// Master output: 8-bit median-filtered gray pixel
// -----------------------------------------------------------------------
image_filter #(
    .WIDTH (WIDTH),
    .HEIGHT(HEIGHT)
) u_image_filter (
    .clk            (s01_axis_aclk),
    .reset          (s01_axis_aresetn),

    // AXI4-S slave — receives grayscale pixels from this wrapper
    .s_axis_tvalid  (s01_axis_tvalid),
    .s_axis_tready  (s01_axis_tready),  // always 1 — no stall
    .s_axis_tdata   (gray),
    .s_axis_tlast   (s01_axis_tlast),
    .s_axis_tuser   (s01_axis_tuser),   // SOF → resets row/col counters

    // AXI4-S master — filtered pixel out
    .m_axis_tvalid  (filt_tvalid),
    .m_axis_tready  (filt_tready),
    .m_axis_tdata   (filt_tdata),
    .m_axis_tlast   (filt_tlast),
    .m_axis_tuser   (filt_tuser)
);

// -----------------------------------------------------------------------
// Output register slice
// Absorbs one cycle of backpressure from the downstream DMA.
// filt_tready = 1 when the register is empty OR downstream is consuming.
// -----------------------------------------------------------------------
reg [31:0] out_data_reg;
reg        out_valid_reg;
reg        out_last_reg;
reg        out_user_reg;

assign filt_tready = (!out_valid_reg) || m00_axis_tready;

always @(posedge s01_axis_aclk) begin
    if (!s01_axis_aresetn) begin
        out_data_reg  <= 32'd0;
        out_valid_reg <= 1'b0;
        out_last_reg  <= 1'b0;
        out_user_reg  <= 1'b0;
    end else begin
        if (filt_tvalid && filt_tready) begin
            // Capture filtered pixel; pack 8-bit gray into 32-bit word
            out_data_reg  <= {24'd0, filt_tdata};
            out_valid_reg <= 1'b1;
            out_last_reg  <= filt_tlast;
            out_user_reg  <= filt_tuser;
        end else if (m00_axis_tready && out_valid_reg) begin
            // Downstream consumed the word; clear valid
            out_valid_reg <= 1'b0;
        end
    end
end

// Master AXI4-Stream outputs
assign m00_axis_tvalid = out_valid_reg;
assign m00_axis_tdata  = out_data_reg;
assign m00_axis_tlast  = out_last_reg;
assign m00_axis_tuser  = out_user_reg;

endmodule