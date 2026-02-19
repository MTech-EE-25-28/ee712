`default_nettype wire
`timescale 1 ns / 1 ps
module tb;
reg clk;
reg rst_n;
reg [31 : 0] s01_axis_tdata;
reg  s01_axis_tlast;
reg  s01_axis_tvalid;
reg m00_axis_tready;
reg [95: 0] data_input;
wire s01_axis_tready;
wire m00_axis_tvalid;
wire [31 : 0] m00_axis_tdata;
wire m00_axis_tlast;
reg [63 : 0] data_output = 0;

integer counter_tb = 1;
integer counter_output_tb = 0;
integer counter_reest = 1;

axi_wrapper axi_wrapper11 (
    .s01_axis_aresetn (rst_n),
    .s01_axis_aclk (clk),
    .s01_axis_tdata(s01_axis_tdata),
    .s01_axis_tlast(s01_axis_tlast),
    .s01_axis_tvalid(s01_axis_tvalid),
    .m00_axis_tready(m00_axis_tready),
    .s01_axis_tready(s01_axis_tready),
    .m00_axis_tvalid(m00_axis_tvalid),
    .m00_axis_tdata(m00_axis_tdata),
    .m00_axis_tlast(m00_axis_tlast)
);

localparam CLK_PERIOD = 10;
always begin
    #(CLK_PERIOD/2) clk=~clk;
end

initial begin
    {s01_axis_tdata, s01_axis_tlast, s01_axis_tvalid, m00_axis_tready} <= 0;

    rst_n<=0;
    clk<=0;

    m00_axis_tready <= 1'b1;
     data_input <= 96'h00000000ffffffff00000000;
    @(posedge clk);

	 #200;
	 data_input <= 96'h00000000ffffffff00000001;
    counter_tb <= 1;

	 #200;
	 data_input <= 96'hffffffff0000000000000000;
    counter_tb <= 1;

	 #200;
	 data_input <= 96'hffffffff0000000000000001;
    counter_tb <= 1;

    #200;
	 data_input <= 96'h000000000000000000000000;
    counter_tb <= 1;

    #200;
	 data_input <= 96'h000000000000000000000001;
    counter_tb <= 1;

    #200;
	 data_input <= 96'hffffffffffffffff00000000;
    counter_tb <= 1;

    #200;
	 data_input <= 96'hffffffffffffffff00000001;
    counter_tb <= 1;

    #200;
	 data_input <= 96'h33fa58011c895a9c00000000;
    counter_tb <= 1;

    #200;
	 data_input <= 96'h1c895a9c33fa580100000001;
    counter_tb <= 1;

end

always @(posedge clk) begin
    if(counter_reest < 4) begin
        counter_reest = counter_reest + 1;
    end else if(counter_reest == 4) begin
        rst_n <= 1'b1;
        counter_reest = 10;
    end
    else begin
        if (s01_axis_tready) begin
            if (counter_tb == 3) begin
                s01_axis_tdata <= data_input[(3-counter_tb)*32+:32];
                s01_axis_tlast <= 1'b1;
                counter_tb = counter_tb + 1;
            end else if(counter_tb == 4) begin
                s01_axis_tvalid <= 1'b0;
                {s01_axis_tdata, s01_axis_tlast} <= 0;
            end
            else begin
                s01_axis_tlast <= 0;
                s01_axis_tdata <= data_input[(3-counter_tb)*32+:32];
                s01_axis_tvalid <= 1'b1;
                counter_tb = counter_tb + 1;
            end
        end
    end
end

always @(posedge clk) begin
    if (m00_axis_tvalid) begin
        if(m00_axis_tlast) begin
            data_output[(1-counter_output_tb)*32+:32] <= m00_axis_tdata;
            m00_axis_tready <= 1'b1;
            counter_output_tb = 0;
        end else begin
            data_output[(1-counter_output_tb)*32+:32] <= m00_axis_tdata;
            m00_axis_tready <= 1'b1;
            counter_output_tb = counter_output_tb + 1;
        end

    end else begin
        counter_output_tb = 0;
    end
end

endmodule