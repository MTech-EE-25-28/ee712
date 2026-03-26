
module cmp_swap (
    input  wire [7:0] a,
    input  wire [7:0] b,
    output wire [7:0] max,
    output wire [7:0] min
);


assign max = (a > b) ? a : b;
assign min = (a > b) ? b : a;

endmodule