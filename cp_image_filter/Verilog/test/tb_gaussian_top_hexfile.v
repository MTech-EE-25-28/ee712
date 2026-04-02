`timescale 1ns / 1ps

// =============================================================================
// tb_gaussian_top_hexfile.v
// =============================================================================
// Testbench for gaussian_top module using HEX file inputs.
//
// This testbench verifies the functionality of the Gaussian filter by:
// 1. Reading input image pixels from a HEX file
// 2. Reading expected (golden) output pixels from another HEX file
// 3. Streaming input pixels into the DUT using AXI4-Stream protocol
// 4. Comparing DUT output with golden reference pixel-by-pixel
//
// ----------------------------------------------------------------------------
// Test Configuration:
// ----------------------------------------------------------------------------
// Image Size  : 225 × 225 pixels
// Total Pixels: 50625
// Frames      : 3 (repeated testing)
// Data Width  : 8-bit grayscale
//
// ----------------------------------------------------------------------------
// Clock:
// ----------------------------------------------------------------------------
// 100 MHz clock (10 ns period)
//
// ----------------------------------------------------------------------------
// Verification Strategy:
// ----------------------------------------------------------------------------
// - Input pixels streamed continuously (no backpressure)
// - Output checked when m_tvalid is HIGH
// - PASS/FAIL reported per frame
//
// =============================================================================

module tb_gaussian_top_hexfile;

//
// =======================
// Parameters
// =======================
//
parameter WIDTH  = 225;
parameter HEIGHT = 225;
parameter N      = WIDTH * HEIGHT;
parameter FRAMES = 3;
parameter DW     = 8;

//
// =======================
// AXI Stream Signals
// =======================
//

// Clock and reset
reg aclk    = 0;
reg aresetn = 0;

// AXI Stream Slave (Input to DUT)
reg  [DW-1:0] s_tdata  = 0;
reg           s_tvalid = 0;
reg           s_tlast  = 0;
wire          s_tready;

// AXI Stream Master (Output from DUT)
wire [DW-1:0] m_tdata;
wire          m_tvalid;
wire          m_tlast;
reg           m_tready = 1;   // Always ready to receive

//
// =======================
// DUT Instantiation
// =======================
//
gaussian_top #(
    .IMG_WIDTH  (WIDTH),
    .IMG_HEIGHT (HEIGHT),
    .DATA_WIDTH (DW)
) dut (
    .aclk          (aclk),
    .aresetn       (aresetn),
    .s_axis_tdata  (s_tdata),
    .s_axis_tvalid (s_tvalid),
    .s_axis_tready (s_tready),
    .s_axis_tlast  (s_tlast),
    .m_axis_tdata  (m_tdata),
    .m_axis_tvalid (m_tvalid),
    .m_axis_tready (m_tready),
    .m_axis_tlast  (m_tlast)
);

//
// =======================
// Clock Generation
// =======================
// 100 MHz clock → 10 ns period
//
always #5 aclk = ~aclk;

//
// =======================
// Memory for Test Data
// =======================
//
reg [DW-1:0] input_pixels  [0:N-1];   // Input image
reg [DW-1:0] golden_pixels [0:N-1];   // Expected output

//
// =======================
// Output Checker
// =======================
// Compares DUT output with golden reference
//
integer out_idx, frame_idx, errors;

initial begin
    out_idx   = 0;
    frame_idx = 0;
    errors    = 0;

    // Wait until reset is deasserted
    wait (aresetn);

    forever begin
        @(posedge aclk);

        if (m_tvalid && m_tready) begin

            // Compare DUT output with golden reference
            if (m_tdata !== golden_pixels[out_idx % N]) begin
                $display("FAIL frame %0d pixel %0d: DUT=0x%02h, GOLDEN=0x%02h",
                         frame_idx, out_idx % N,
                         m_tdata, golden_pixels[out_idx % N]);
                errors = errors + 1;
            end

            out_idx = out_idx + 1;

            // End of frame check
            if ((out_idx % N) == 0) begin
                if (errors == 0)
                    $display("PASS frame %0d: all %0d pixels matched",
                             frame_idx, N);
                else
                    $display("FAIL frame %0d: %0d / %0d mismatches",
                             frame_idx, errors, N);

                errors    = 0;
                frame_idx = frame_idx + 1;

                // Stop simulation after required frames
                if (frame_idx >= FRAMES) $finish;
            end
        end
    end
end

//
// =======================
// Input Driver
// =======================
// Streams pixel data into DUT continuously
//
integer frame, pix;

initial begin

    // Load input and golden data from HEX files
    $readmemh("C:/Users/tusmu/Downloads/files/Verilog/dumps/gray_input.hex", input_pixels);
    $readmemh("C:/Users/tusmu/Downloads/files/Verilog/dumps/gray_filtered.hex", golden_pixels);

    // Debug prints
    $display("First input pixel  = %h", input_pixels[0]);
    $display("First golden pixel = %h", golden_pixels[0]);

    // Apply reset
    aresetn = 0;
    repeat(8) @(posedge aclk);
    aresetn = 1;
    repeat(4) @(posedge aclk);

    // Send multiple frames
    for (frame = 0; frame < FRAMES; frame = frame + 1) begin

        for (pix = 0; pix < N; pix = pix + 1) begin
            @(posedge aclk); #1;

            s_tvalid <= 1'b1;
            s_tdata  <= input_pixels[pix];

            // Assert tlast at end of each row
            s_tlast  <= ((pix % WIDTH) == (WIDTH - 1));
        end

        // End of frame gap
        @(posedge aclk); #1;
        s_tvalid <= 1'b0;
        s_tlast  <= 1'b0;

        @(posedge aclk); // small gap between frames
    end
end

//
// =======================
// Timeout Protection
// =======================
// Prevents infinite simulation
//
initial begin
    #(FRAMES * N * 10 * 2 + 10000);
    $display("TIMEOUT");
    $finish;
end

endmodule
