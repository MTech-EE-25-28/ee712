`timescale 1ns/1ps

// testbench for the pipelined sort module.
module tb_sort;

// DUT signals
reg        clk, rst, start;
reg  [7:0] p0, p1, p2, p3, p4, p5, p6, p7, p8;
wire [7:0] median;

sort dut (
    .clk(clk), .rst(rst), .start(start),
    .in_pixel_0(p0), .in_pixel_1(p1), .in_pixel_2(p2),
    .in_pixel_3(p3), .in_pixel_4(p4), .in_pixel_5(p5),
    .in_pixel_6(p6), .in_pixel_7(p7), .in_pixel_8(p8),
    .out_pixel(median)
);

// Clock : 10 ns period
initial clk = 0;
always #5 clk = ~clk;

// Test vectors: {pixels[0..8], expected_median}
integer pass = 0, fail = 0;

task apply_and_check;
    input [7:0] i0,i1,i2,i3,i4,i5,i6,i7,i8;
    input [7:0] expected;
    input [63:0] label;
    integer k;
    begin
        // Drive inputs
        p0=i0; p1=i1; p2=i2; p3=i3; p4=i4;
        p5=i5; p6=i6; p7=i7; p8=i8;
        @(posedge clk); // sample inputs on clock edge
        // Wait 10 pipeline cycles for result
        // repeat (10) @(posedge clk);
        // #1; // sample after clock edge
        // if (median === expected) begin
        //     $display("PASS [%0d] median=%0d", label, median);
        //     pass = pass + 1;
        // end else begin
        //     $display("FAIL [%0d] got=%0d expected=%0d", label, median, expected);
        //     fail = fail + 1;
        // end
    end
endtask

initial begin
    // Reset
    rst = 1; start = 0;
    p0=0; p1=0; p2=0; p3=0; p4=0; p5=0; p6=0; p7=0; p8=0;
    repeat (3) @(posedge clk);
    rst = 0; start = 1;
    @(posedge clk);

    // Test 1: ascending [1..9] => sorted [1,2,3,4,5,6,7,8,9], median=5
    apply_and_check(1,2,3,4,5,6,7,8,9, 8'd5, 1);

    // Test 2: descending [9..1]
    apply_and_check(9,8,7,6,5,4,3,2,1, 8'd5, 2);

    // Test 3: all identical, median=7
    apply_and_check(7,7,7,7,7,7,7,7,7, 8'd7, 3);

    // Test 4: random [3,1,4,1,5,9,2,6,5]
    //         sorted => [1,1,2,3,4,5,5,6,9] -> median=4
    apply_and_check(3,1,4,1,5,9,2,6,5, 8'd4, 4);

    // Test 5: one outlier high [50,50,50,50,50,50,50,50,255]
    //         sorted => [50,50,50,50,50,50,50,50,255] -> median=50
    apply_and_check(50,50,50,50,50,50,50,50,255, 8'd50, 5);

    // Test 6: boundary [0,0,0,0,128,255,255,255,255] => median=128
    apply_and_check(255,0,255,0,128,255,0,255,0, 8'd128, 6);

    // $display("-------------------------------");
    // $display("Results: %0d passed, %0d failed", pass, fail);
    repeat (15) @(posedge clk);
    $finish;
end

// Optional: dump waveforms
initial begin
    $dumpfile("./Verilog/dumps/tb_sort.vcd");
    $dumpvars(0, tb_sort);
end

endmodule
