`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02.04.2026 01:23:23
// Design Name: 
// Module Name: tb_sobel_filter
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

module tb_sobel_filter;

    parameter WIDTH  = 225;
    parameter HEIGHT = 225;
    parameter TOTAL_PIXELS = WIDTH*HEIGHT;

    reg clk;
    reg reset;   // active-low reset

    // AXI4-Stream input
    reg        s_axis_tvalid;
    wire       s_axis_tready;
    reg [7:0]  s_axis_tdata;
    reg        s_axis_tlast;
    reg        s_axis_tuser;

    // AXI4-Stream output
    wire       m_axis_tvalid;
    reg        m_axis_tready;
    wire [7:0] m_axis_tdata;
    wire       m_axis_tlast;
    wire       m_axis_tuser;

    // input image memory
    reg [7:0] input_mem [0:TOTAL_PIXELS-1];

    integer i;
    integer outfile;
    integer out_count;

    // DUT
    image_filter_sobel #(
        .WIDTH(WIDTH),
        .HEIGHT(HEIGHT)
    ) dut (
        .clk(clk),
        .reset(reset),

        .s_axis_tvalid(s_axis_tvalid),
        .s_axis_tready(s_axis_tready),
        .s_axis_tdata(s_axis_tdata),
        .s_axis_tlast(s_axis_tlast),
        .s_axis_tuser(s_axis_tuser),

        .m_axis_tvalid(m_axis_tvalid),
        .m_axis_tready(m_axis_tready),
        .m_axis_tdata(m_axis_tdata),
        .m_axis_tlast(m_axis_tlast),
        .m_axis_tuser(m_axis_tuser)
    );

    // Clock generation
    always #5 clk = ~clk;

    // Output capture
    always @(posedge clk) begin
        if (m_axis_tvalid && m_axis_tready) begin
            $fwrite(outfile, "%02x\n", m_axis_tdata);
            out_count = out_count + 1;
        end
    end

    initial begin
        clk = 0;
        reset = 0;

        s_axis_tvalid = 0;
        s_axis_tdata  = 0;
        s_axis_tlast  = 0;
        s_axis_tuser  = 0;

        m_axis_tready = 1;
        out_count = 0;

        // Read input hex file
        $readmemh("C:/Users/HP/Downloads/A_image_out.hex", input_mem);

        // Open output file
        outfile = $fopen("C:/Users/HP/Downloads/A_image_output.hex", "w");
        if (outfile == 0) begin
            $display("ERROR: cannot open sobel_output.hex");
            $finish;
        end

        $display("===============================================");
        $display(" SOBEL FILTER TESTBENCH STARTED ");
        $display(" WIDTH=%0d HEIGHT=%0d TOTAL_PIXELS=%0d", WIDTH, HEIGHT, TOTAL_PIXELS);
        $display("===============================================");

        // Apply reset (active-low)
        #20;
        reset = 1;

        // Wait few cycles
        repeat(5) @(posedge clk);

        // Start streaming pixels
        s_axis_tvalid = 1;

        for (i = 0; i < TOTAL_PIXELS; i = i + 1) begin

            s_axis_tdata = input_mem[i];

            // SOF at first pixel
            if (i == 0)
                s_axis_tuser = 1;
            else
                s_axis_tuser = 0;

            // TLAST at end of each row
            if ((i % WIDTH) == (WIDTH-1))
                s_axis_tlast = 1;
            else
                s_axis_tlast = 0;

            @(posedge clk);
        end

        // Stop input streaming
        s_axis_tvalid = 0;
        s_axis_tdata  = 0;
        s_axis_tlast  = 0;
        s_axis_tuser  = 0;

        // Flush pipeline
        repeat(200) @(posedge clk);

        $fclose(outfile);

        $display("===============================================");
        $display(" DONE. Output pixels written = %0d", out_count);
        $display(" File generated: C:/Users/HP/Downloads/sobel_output_1.hex");
        $display("===============================================");

        #20;
        $finish;
    end

endmodule