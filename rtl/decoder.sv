// Instruction decoder: register fields, immediate and all control signals for one RV32I instruction.
module decoder
(
  input  logic [31:0] instr,
  output logic [4:0]  rs1,
  output logic [4:0]  rs2,
  output logic [4:0]  rd,
  output logic [31:0] imm,
  output logic [2:0]  funct3,
  output logic [3:0]  alu_op,
  output logic [1:0]  a_sel,      // A_RS1 / A_PC / A_ZERO
  output logic        b_imm,      // 1: operand B is the immediate
  output logic        reg_write,
  output logic [1:0]  wb_sel,     // WB_ALU / WB_MEM / WB_PC4
  output logic        mem_read,
  output logic        mem_write,
  output logic        is_branch,
  output logic        is_jal,
  output logic        is_jalr,
  output logic        uses_rs1,
  output logic        uses_rs2,
  output logic        illegal
);
  `include "rv32i_defs.svh"
  logic [6:0] opcode, funct7;

  assign opcode = instr[6:0];
  assign funct7 = instr[31:25];
  assign funct3 = instr[14:12];
  assign rs1    = instr[19:15];
  assign rs2    = instr[24:20];
  assign rd     = instr[11:7];

  // ALU operation for OP / OP-IMM (funct7[5] selects SUB/SRA; only shifts use it for OP-IMM)
  function automatic logic [3:0] arith(input logic [2:0] f3, input logic alt);
    case (f3)
      3'b000:  arith = alt ? ALU_SUB : ALU_ADD;
      3'b001:  arith = ALU_SLL;
      3'b010:  arith = ALU_SLT;
      3'b011:  arith = ALU_SLTU;
      3'b100:  arith = ALU_XOR;
      3'b101:  arith = alt ? ALU_SRA : ALU_SRL;
      3'b110:  arith = ALU_OR;
      default: arith = ALU_AND;
    endcase
  endfunction

  always_comb begin
    // safe defaults = NOP
    imm = 32'b0; alu_op = ALU_ADD; a_sel = A_RS1; b_imm = 1'b0;
    reg_write = 1'b0; wb_sel = WB_ALU; mem_read = 1'b0; mem_write = 1'b0;
    is_branch = 1'b0; is_jal = 1'b0; is_jalr = 1'b0; uses_rs1 = 1'b0; uses_rs2 = 1'b0; illegal = 1'b0;

    case (opcode)
      OP_LUI: begin
        imm = {instr[31:12], 12'b0}; alu_op = ALU_PASS_B; a_sel = A_ZERO; b_imm = 1'b1; reg_write = 1'b1;
      end
      OP_AUIPC: begin
        imm = {instr[31:12], 12'b0}; a_sel = A_PC; b_imm = 1'b1; reg_write = 1'b1;
      end
      OP_JAL: begin
        imm = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
        is_jal = 1'b1; reg_write = 1'b1; wb_sel = WB_PC4;
      end
      OP_JALR: begin
        imm = {{20{instr[31]}}, instr[31:20]};
        is_jalr = 1'b1; reg_write = 1'b1; wb_sel = WB_PC4; uses_rs1 = 1'b1; b_imm = 1'b1;
        illegal = (funct3 != 3'b000);
      end
      OP_BRANCH: begin
        imm = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
        is_branch = 1'b1; uses_rs1 = 1'b1; uses_rs2 = 1'b1;
        illegal = (funct3 == 3'b010 || funct3 == 3'b011);
      end
      OP_LOAD: begin
        imm = {{20{instr[31]}}, instr[31:20]};
        b_imm = 1'b1; mem_read = 1'b1; reg_write = 1'b1; wb_sel = WB_MEM; uses_rs1 = 1'b1;
        illegal = !(funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010 || funct3 == 3'b100 || funct3 == 3'b101);
      end
      OP_STORE: begin
        imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
        b_imm = 1'b1; mem_write = 1'b1; uses_rs1 = 1'b1; uses_rs2 = 1'b1;
        illegal = funct3 > 3'b010;
      end
      OP_IMM: begin
        imm = {{20{instr[31]}}, instr[31:20]};
        alu_op = arith(funct3, (funct3 == 3'b101) && funct7[5]);
        b_imm = 1'b1; reg_write = 1'b1; uses_rs1 = 1'b1;
      end
      OP_REG: begin
        alu_op = arith(funct3, funct7[5]);
        reg_write = 1'b1; uses_rs1 = 1'b1; uses_rs2 = 1'b1;
        illegal = (funct7 != 7'b0000000) && !(funct7 == 7'b0100000 && (funct3 == 3'b000 || funct3 == 3'b101));
      end
      OP_FENCE, OP_SYSTEM: ;  // FENCE, ECALL, EBREAK: executed as NOP (single hart, no CSRs)
      default: illegal = 1'b1;
    endcase
    if (illegal) begin  // never let an illegal instruction change state
      reg_write = 1'b0; mem_read = 1'b0; mem_write = 1'b0; is_branch = 1'b0; is_jal = 1'b0; is_jalr = 1'b0;
    end
  end
endmodule
