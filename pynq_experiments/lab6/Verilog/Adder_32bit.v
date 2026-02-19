
module Adder_32bit (
    input wire clk,
    input wire reset_n,
    input wire init,

    input wire [31:0] inp_A,
    input wire [31:0] inp_B,
    input wire Cin,
    output wire [31:0] Sum,
    output wire Cout,

    output wire output_valid
);

reg output_valid_reg = 0;
reg [31:0] Sum_reg = 0;
reg Cout_reg = 0;
reg delay_reg = 0;


assign output_valid = output_valid_reg;
assign Cout = Cout_reg;
assign Sum = Sum_reg;

always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        output_valid_reg <= 0;
        Cout_reg <= 0;
        Sum_reg <= 0;
        delay_reg <= 0;
    end
    else begin
        if (init) begin
            {Cout_reg, Sum_reg} <= inp_A + inp_B + Cin;
            output_valid_reg <= 0;
            delay_reg <= 1;
        end
        if (delay_reg) begin
            delay_reg <= 0;
            output_valid_reg <= 1;
        end
    end
end

endmodule