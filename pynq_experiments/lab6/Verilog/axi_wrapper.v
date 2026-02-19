
module axi_wrapper #
(
	parameter integer INPUT_DATA_WIDTH	= 96,
	parameter integer OUTPUT_DATA_WIDTH = 64,
	parameter integer C_S01_AXIS_TDATA_WIDTH	= 32,
	parameter integer C_M00_AXIS_TDATA_WIDTH	= 32
)
(
	input wire  s01_axis_aclk,
	input wire  s01_axis_aresetn,
	output wire  s01_axis_tready,
	input wire [C_S01_AXIS_TDATA_WIDTH-1 : 0] s01_axis_tdata,
	input wire  s01_axis_tlast,
	input wire  s01_axis_tvalid,

	output wire  m00_axis_tvalid,
	output wire [C_M00_AXIS_TDATA_WIDTH-1 : 0] m00_axis_tdata,
	output wire  m00_axis_tlast,
	input wire  m00_axis_tready
);

reg m00_axis_tvalid_flag1 = 0;
reg pre_output_valid = 0;

reg [31:0] inp_A_reg = 0;
reg [31:0] inp_B_reg = 0;
reg Cin_reg = 0;
reg s01_axis_tready_flag = 1;
reg [C_M00_AXIS_TDATA_WIDTH-1 : 0] outgoing_dma_data = 0;
reg m00_axis_tvalid_flag = 0;
reg m00_axis_tlast_flag = 0;
reg init_reg;

wire [31:0] inp_A;
wire [31:0] inp_B;
wire Cin;
wire [31:0] Sum;
wire Cout;
wire init;
wire output_valid;

assign inp_A = inp_A_reg;
assign inp_B = inp_B_reg;
assign Cin = Cin_reg;
assign init = init_reg;
assign s01_axis_tready = s01_axis_tready_flag;
assign m00_axis_tdata = outgoing_dma_data;
assign m00_axis_tvalid = m00_axis_tvalid_flag;
assign m00_axis_tlast = m00_axis_tlast_flag;

integer counter = 2;
integer counter_output = 0;


// ----------------------------------------------------------------
// 	The input data is 96 bits wide, consisting of three parts:
//   - First 32 bits: Input A
//   - Next 32 bits: Input B
//   - Last 32 bits (LSB): Carry-in (only the least significant bit is used)
//
// Due to AXI limitations, data is received in 32-bit packets per clock cycle.
// This means we need 3 clock cycles to read the full 65-bit input:
//   - Cycle 1: Read 32 bits (Input A)
//   - Cycle 2: Read 32 bits (Input B)
//   - Cycle 3: Read 1 bit (Carry-in)
//
// The output consists of a 33-bit result:
//   - 32 bits for the sum
//   - 1 bit for carry-out
//
// Since we can only send 32 bits per cycle, it takes 2 clock cycles to transmit the output:
//   - Cycle 1: Send 1-bit carry-out (packed in 32-bit format)
//   - Cycle 2: Send 32-bit sum
// ----------------------------------------------------------------

Adder_32bit Adder_32bit_core
								(
								.clk(s01_axis_aclk),
								.reset_n(s01_axis_aresetn),
								.init(init),
								.inp_A(inp_A),
								.inp_B(inp_B),
								.Cin(Cin),
								.Sum(Sum),
								.Cout(Cout),
								.output_valid(output_valid));


always @(posedge s01_axis_aclk or negedge s01_axis_aresetn) begin
	// Receiver act as a Slave (send the data through AXI)
		pre_output_valid <= output_valid;
	if (!s01_axis_aresetn) begin
		m00_axis_tvalid_flag <= 0;
		m00_axis_tlast_flag <= 0;
		counter_output = 0;
	end else begin

		if (output_valid && !pre_output_valid) begin
			m00_axis_tvalid_flag1 <= 1'b1;
		end
		// The reason for using `m00_axis_tvalid_flag1` instead of `m00_axis_tvalid_flag`:
		//
		// - `output_valid` is asserted high when the output sum is valid, and it remains high
		//   as long as the previous output is valid and no new input has arrived.
		//
		// - `pre_output_valid` is set high one cycle after `output_valid` (pre_output_valid <= output_valid;).
		//
		// - The following condition detects the rising edge of `output_valid`:
		//   if (output_valid && !pre_output_valid) begin
		//       m00_axis_tvalid_flag1 <= 1'b1;
		//   end
		//
		// - As soon as `output_valid` goes high, we set `m00_axis_tvalid_flag1` high.
		//   After two clock cycles, we reset `m00_axis_tvalid_flag1` to low.
		//
		// - Since `output_valid` remains high until a new input arrives, we need this
		//   rising edge detector to ensure `m00_axis_tvalid_flag1` is asserted only on
		//   the transition from low to high, preventing continuous assertion.

		// Data transfer occurs only when "m00_axis_tvalid_flag1" = 1 and m00_axis_tready = 1.
		// make the signal high/low according to the rules of AXI stream mentioned in the lab document

		if (m00_axis_tready && m00_axis_tvalid_flag1) begin  /// Task 1 ///
			if(counter_output == 0) begin
				outgoing_dma_data <= {31'b0, Cout};
				// increment the counter
				counter_output = counter_output + 1'b1;
				m00_axis_tvalid_flag <= 1'b1; /// Task 2 ///
				m00_axis_tlast_flag <= 1'b0;  /// Task 3 ///
			end
			else if (counter_output == 1) begin
				outgoing_dma_data <= Sum;
				// increment the counter
				counter_output = counter_output + 1'b1; /// Task 4 /////
				// /// Task 5 /// assign values for m00_axis_tvalid_flag and m00_axis_tlast_flag
				m00_axis_tvalid_flag <= 1'b1;
				m00_axis_tlast_flag <= 1'b1;
			end
			else begin
				// Assign the correct value of counter
				counter_output = 1'b0; /// Task 6 ///
				m00_axis_tvalid_flag1 <= 1'b0;
				// /// Task 7 /// assign values for m00_axis_tvalid_flag and m00_axis_tlast_flag
				m00_axis_tvalid_flag <= 1'b0;
				m00_axis_tlast_flag <= 1'b0;
			end
		end
	end
end

always @ (posedge s01_axis_aclk or negedge s01_axis_aresetn) begin
	// Receiver act as a Slave (read the data from AXI)
	if(!s01_axis_aresetn) begin
		counter = 2;
		s01_axis_tready_flag <= 1'b1;
		init_reg <= 1'b0;
	end else begin
		// init_reg is high only when tlast signal is high
		init_reg <= 1'b0;

		// Data transfer happens only when s01_axis_tvalid = 1 and s01_axis_tready = 1.
		if(s01_axis_tvalid && s01_axis_tready) begin /// Task 8 ///
			if(~s01_axis_tlast) begin
				if(counter==2) begin
					// assign value of operand 1
					inp_A_reg <= s01_axis_tdata;
					counter = counter - 1;
				end
				else begin
					// assign value of operand 2
					inp_B_reg <= s01_axis_tdata; /// Task 9 ///
					counter = counter - 1;
				end
			end
			else begin
				// assign value of carry in
				Cin_reg <= s01_axis_tdata[0]; /// Task 10 ///
				s01_axis_tready_flag <= 1'b0;
				counter = 2;
				init_reg <= 1'b1;
			end
		end

		// When the current input has been completely read and the output is valid,
		// it indicates that the slave is ready to accept new data.
		if (output_valid && ~init && ~s01_axis_tlast) begin
			s01_axis_tready_flag <= 1'b1;
		end
	end
end
endmodule