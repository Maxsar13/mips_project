module data_forward(
	input logic [4:0] id_ex_rs1,
	input logic [4:0] id_ex_rs2,
	input logic [4:0] id_ex_rs3,
	input logic [4:0] ex_wb_rd,
	input logic [24:0] id_ex_instr_out,

	input logic ex_wb_reg_write,

	
	output logic forward_rs1,
	output logic forward_rs2,
	output logic forward_rs3
	);	
	
	logic id_ex_rs1_valid;
	logic id_ex_rs2_valid;
	logic id_ex_rs3_valid;
	
	always_comb begin
		id_ex_rs1_valid = 1'b0;
		id_ex_rs2_valid = 1'b0;
		id_ex_rs3_valid = 1'b0;

		casez (id_ex_instr_out[24:23])
			2'b0?: id_ex_rs1_valid = 1'b1;
			2'b10: begin
				id_ex_rs1_valid = 1'b1;
				id_ex_rs2_valid = 1'b1;
				id_ex_rs3_valid = 1'b1;
			end
			2'b11: begin
				case (id_ex_instr_out[18:15])
					4'b0000: ; // NOP has no source registers
					4'b0011, 4'b0110, 4'b1010, 4'b1100:
						id_ex_rs1_valid = 1'b1;
					default: begin
						id_ex_rs1_valid = 1'b1;
						id_ex_rs2_valid = 1'b1;
					end
				endcase
			end
			default: ;
		endcase
	end
	
	assign forward_rs1 = id_ex_rs1_valid && ex_wb_reg_write && (ex_wb_rd != '0) && (id_ex_rs1 != '0) && (id_ex_rs1 == ex_wb_rd);
	assign forward_rs2 = id_ex_rs2_valid && ex_wb_reg_write && (ex_wb_rd != '0) && (id_ex_rs2 != '0) && (id_ex_rs2 == ex_wb_rd);
	assign forward_rs3 = id_ex_rs3_valid && ex_wb_reg_write && (ex_wb_rd != '0) && (id_ex_rs3 != '0) && (id_ex_rs3 == ex_wb_rd);
	
endmodule
