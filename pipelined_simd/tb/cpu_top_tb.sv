`timescale 1ns/1ps

module cpu_top_tb;
    localparam int PROGRAM_LENGTH = 50;      // instructions in cpu_program.mem
    localparam int EXPECTED_REGISTERS = 32;  // lines in cpu_expected.mem
    localparam int RUN_CYCLES = 60;          // program length + pipeline drain + margin
    localparam logic [24:0] NOP = 25'b11_0000_0000_00000_00000_00000;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic [127:0] expected_regs [0:31];
    integer results_file;
    integer cycle;
    integer failures;
    integer forwarding_events;
    integer invalid_forwarding_events;

    // instruction coverage: which instructions reached the EX stage
    bit seen_li;
    bit seen_r3 [16];
    bit seen_r4 [8];

    cpu_top dut (
        .clk(clk),
        .rst(rst)
    );

    always #5 clk = ~clk;

    initial begin
        results_file = $fopen("tb/cpu_results.log", "w");
        if (results_file == 0)
            $fatal(1, "Could not open tb/cpu_results.log");

        for (int i = 0; i < 64; i++)
            dut.instruction_buffer_inst.buffer[i] = NOP;
        $readmemb("tb/cpu_program.mem", dut.instruction_buffer_inst.buffer, 0,
                  PROGRAM_LENGTH - 1);

        for (int i = 0; i < 32; i++)
            expected_regs[i] = '0;
        $readmemh("tb/cpu_expected.mem", expected_regs, 0, EXPECTED_REGISTERS - 1);

        cycle = 0;
        failures = 0;
        forwarding_events = 0;
        invalid_forwarding_events = 0;
        seen_li = 0;
        foreach (seen_r3[i]) seen_r3[i] = 0;
        foreach (seen_r4[i]) seen_r4[i] = 0;
        $fdisplay(
            results_file,
            "cycle IF_instruction ID_instruction EX_instruction ID_rs1 ID_rs2 ID_rs3 EX_rs1 EX_rs2 EX_rs3 ALU_result WB_rd WB_data WB_en fwd_rs1 fwd_rs2 fwd_rs3"
        );

        repeat (2) @(negedge clk);
        rst = 1'b0;
        repeat (RUN_CYCLES) @(posedge clk);
        #1;

        // ---- final register values
        for (int i = 0; i < 32; i++) begin
            if (dut.regfile_inst.regs[i] !== expected_regs[i]) begin
                failures++;
                $display("FAIL r%0d: expected %h, got %h", i,
                         expected_regs[i], dut.regfile_inst.regs[i]);
            end
        end

        // ---- every instruction was executed
        if (!seen_li) begin
            failures++;
            $display("FAIL: program never executed li");
        end
        for (int op = 0; op < 16; op++) begin
            if (!seen_r3[op]) begin
                failures++;
                $display("FAIL: program never executed R3 opcode %04b", 4'(op));
            end
        end
        for (int mode = 0; mode < 8; mode++) begin
            if (!seen_r4[mode]) begin
                failures++;
                $display("FAIL: program never executed R4 mode %03b", 3'(mode));
            end
        end

        // ---- forwarding
        if (forwarding_events == 0) begin
            failures++;
            $display("FAIL: program exercised no forwarding paths");
        end
        if (invalid_forwarding_events != 0) begin
            failures++;
            $display("FAIL: observed %0d invalid forwarding events",
                     invalid_forwarding_events);
        end

        $fclose(results_file);
        if (failures != 0)
            $fatal(1, "CPU regression failed: %0d check(s) failed", failures);
        $display("PASS: 32 registers correct, all 25 instructions executed, %0d forwarding events",
                 forwarding_events);
        $finish;
    end

    always @(posedge clk) begin
        #1;
        if (!rst) begin
            $fdisplay(
                results_file,
                "%0d %h %h %h %h %h %h %h %h %h %h r%0d %h %b %b %b %b",
                cycle,
                dut.instruction,
                dut.if_id_instr_out,
                dut.id_ex_instr_out,
                dut.rs1,
                dut.rs2,
                dut.rs3,
                dut.id_ex_rs1_out,
                dut.id_ex_rs2_out,
                dut.id_ex_rs3_out,
                dut.rd_out,
                dut.ex_wb_wr_addr_out,
                dut.ex_wb_rd_out_out,
                dut.ex_wb_write_en_out,
                dut.forward_rs1,
                dut.forward_rs2,
                dut.forward_rs3
            );

            // record which instruction is in EX this cycle
            casez (dut.id_ex_instr_out[24:23])
                2'b0?: seen_li = 1;
                2'b10: seen_r4[dut.id_ex_instr_out[22:20]] = 1;
                2'b11: seen_r3[dut.id_ex_instr_out[18:15]] = 1;
            endcase

            if ((dut.forward_rs1 && (dut.id_ex_rs1 != '0)) ||
                (dut.forward_rs2 && (dut.id_ex_rs2 != '0)) ||
                (dut.forward_rs3 && (dut.id_ex_rs3 != '0)))
                forwarding_events++;
            if ((dut.forward_rs1 && !dut.data_forward_inst.id_ex_rs1_valid) ||
                (dut.forward_rs2 && !dut.data_forward_inst.id_ex_rs2_valid) ||
                (dut.forward_rs3 && !dut.data_forward_inst.id_ex_rs3_valid))
                invalid_forwarding_events++;
            cycle++;
        end
    end

    initial begin
        #10000;
        $fatal(1, "CPU testbench timed out");
    end
endmodule
