
// tb_image_filter.v
// Testbench for image_filter with AXI4-Stream slave interface.
// flt_type=2'b01 selects the median filter (matches gray_filtered.hex golden).
module tb_image_filter;

parameter WIDTH  = 225;
parameter HEIGHT = 225;
parameter N      = WIDTH * HEIGHT;
parameter FRAMES = 1;

reg        clk;
reg        reset;
reg  [1:0] flt_type;       // 2'b00=sobel  2'b01=median  2'b10=gaussian

// AXI4-Stream slave stimulus
reg        s_axis_tvalid;
reg  [7:0] s_axis_tdata;
reg        s_axis_tlast;
reg        s_axis_tuser;   // start-of-frame

// AXI4-Stream master monitor
wire       m_axis_tvalid;
wire [7:0] m_axis_tdata;
wire       m_axis_tlast;
wire       m_axis_tuser;
reg        m_axis_tready;  // downstream always ready in this TB

// DUT
image_filter #(
    .WIDTH (WIDTH),
    .HEIGHT(HEIGHT)
) dut (
    .clk            (clk),
    .reset          (reset),
    .flt_type       (flt_type),
    // slave
    .s_axis_tvalid  (s_axis_tvalid),
    .s_axis_tready  (),
    .s_axis_tdata   (s_axis_tdata),
    .s_axis_tlast   (s_axis_tlast),
    .s_axis_tuser   (s_axis_tuser),
    // master
    .m_axis_tvalid  (m_axis_tvalid),
    .m_axis_tready  (m_axis_tready),
    .m_axis_tdata   (m_axis_tdata),
    .m_axis_tlast   (m_axis_tlast),
    .m_axis_tuser   (m_axis_tuser)
);

reg  [7:0] input_pixels  [0:N-1];
reg  [7:0] golden_pixels [0:N-1];

always #5 clk = ~clk;  // 100 MHz

integer frame, pix;

initial begin
    $readmemh("./Verilog/dumps/gray_input.hex",    input_pixels);
    $readmemh("./Verilog/dumps/gray_filtered.hex", golden_pixels);
    $dumpfile("./Verilog/dumps/tb_image_filter.vcd");
    $dumpvars(0, tb_image_filter);

    clk           = 0;
    reset         = 0;
    m_axis_tready = 1;  // downstream always ready
    flt_type      = 2'b11;  // median
    s_axis_tvalid = 0;
    s_axis_tdata  = 0;
    s_axis_tlast  = 0;
    s_axis_tuser  = 0;
    #20;
    reset = 1;

    // Stream FRAMES identical frames back-to-back.
    // s_axis_tuser (SOF) resets DUT row/col counters at pixel 0 of each
    // frame — no need to toggle reset between frames.
    for (frame = 0; frame < FRAMES; frame = frame + 1) begin
        for (pix = 0; pix < N; pix = pix + 1) begin
            @(posedge clk); #1;
            s_axis_tvalid <= 1'b1;
            s_axis_tuser  <= (pix == 0);
            s_axis_tlast  <= ((pix % WIDTH) == (WIDTH - 1));
            s_axis_tdata  <= input_pixels[pix];
        end
        @(posedge clk); #1;
        s_axis_tvalid <= 1'b0;
        s_axis_tlast  <= 1'b0;
        s_axis_tuser  <= 1'b0;
        @(posedge clk);  // 1-cycle gap between frames
    end
end

// Checker
integer out_idx, frame_idx, errors;

initial begin
    out_idx   = 0;
    frame_idx = 0;
    errors    = 0;
    wait (reset);

    forever begin
        @(posedge clk);
        if (m_axis_tvalid && m_axis_tready) begin
            if (m_axis_tdata !== golden_pixels[out_idx % N]) begin
                // $display("FAIL frame %0d pixel %0d: got 0x%02h, expected 0x%02h",
                //          frame_idx, out_idx % N, m_axis_tdata,
                //          golden_pixels[out_idx % N]);
                errors = errors + 1;
            end
            out_idx = out_idx + 1;

            if ((out_idx % N) == 0) begin
                if (errors == 0)
                    $display("PASS frame %0d: all %0d pixels matched", frame_idx, N);
                else
                    $display("FAIL frame %0d: %0d / %0d pixels mismatched",
                             frame_idx, errors, N);
                errors    = 0;
                frame_idx = frame_idx + 1;
                if (frame_idx >= FRAMES) $finish;
            end
        end
    end
end

// Timeout
initial begin
    #(FRAMES * N * 10 * 2 + 10000);
    $display("TIMEOUT");
    $finish;
end

endmodule