// RV32I 5-stage pipelined core: IF -> ID -> EX -> MEM -> WB
//
//  * Full forwarding EX/MEM -> EX and MEM/WB -> EX (no stalls for ALU-to-ALU dependencies)
//  * Load-use hazard: 1-cycle stall + bubble
//  * Branches and jumps resolved in EX, static predict-not-taken: 2-cycle penalty when taken (IF/ID + ID/EX flushed)
//  * Memories have combinational read and synchronous write (see soc.sv)
module core
#(
  parameter logic [31:0] RESET_PC = 32'h0000_0000
) (
  input  logic        clk,
  input  logic        rst,
  // instruction memory
  output logic [31:0] imem_addr,
  input  logic [31:0] imem_rdata,
  // data memory
  output logic [31:0] dmem_addr,
  output logic [31:0] dmem_wdata,
  output logic [3:0]  dmem_wstrb,
  output logic        dmem_we,
  output logic        dmem_re,
  input  logic [31:0] dmem_rdata,
  // status / performance counters
  output logic [31:0] cycle_count,
  output logic [31:0] instret_count,
  output logic        illegal_instr
);
  `include "rv32i_defs.svh"

  // ------------------------------------------------------------------ hazard control signals
  logic stall_if_id;     // load-use: hold PC and IF/ID, insert bubble into ID/EX
  logic flush_branch;    // taken branch/jump in EX: squash IF/ID and ID/EX
  logic [31:0] redirect_pc;

  // ------------------------------------------------------------------ IF
  logic [31:0] pc;
  assign imem_addr = pc;

  always_ff @(posedge clk) begin
    if (rst)               pc <= RESET_PC;
    else if (flush_branch) pc <= redirect_pc;
    else if (!stall_if_id) pc <= pc + 32'd4;
  end

  // IF/ID
  logic [31:0] if_id_pc, if_id_instr;
  logic        if_id_valid;
  always_ff @(posedge clk) begin
    if (rst || flush_branch) begin
      if_id_valid <= 1'b0; if_id_instr <= NOP; if_id_pc <= 32'b0;
    end else if (!stall_if_id) begin
      if_id_valid <= 1'b1; if_id_instr <= imem_rdata; if_id_pc <= pc;
    end
  end

  // ------------------------------------------------------------------ ID
  logic [4:0]  id_rs1, id_rs2, id_rd;
  logic [31:0] id_imm, id_rdata1, id_rdata2;
  logic [2:0]  id_funct3;
  logic [3:0]  id_alu_op;
  logic [1:0]  id_a_sel, id_wb_sel;
  logic        id_b_imm, id_reg_write, id_mem_read, id_mem_write, id_is_branch, id_is_jal, id_is_jalr;
  logic        id_uses_rs1, id_uses_rs2, id_illegal;

  decoder u_dec (
    .instr(if_id_instr), .rs1(id_rs1), .rs2(id_rs2), .rd(id_rd), .imm(id_imm), .funct3(id_funct3),
    .alu_op(id_alu_op), .a_sel(id_a_sel), .b_imm(id_b_imm), .reg_write(id_reg_write), .wb_sel(id_wb_sel),
    .mem_read(id_mem_read), .mem_write(id_mem_write), .is_branch(id_is_branch), .is_jal(id_is_jal),
    .is_jalr(id_is_jalr), .uses_rs1(id_uses_rs1), .uses_rs2(id_uses_rs2), .illegal(id_illegal)
  );

  // WB stage signals (declared early: the register file writes from WB)
  logic        wb_reg_write;
  logic [4:0]  wb_rd;
  logic [31:0] wb_value;

  regfile u_rf (
    .clk(clk), .we(wb_reg_write), .waddr(wb_rd), .wdata(wb_value),
    .raddr1(id_rs1), .raddr2(id_rs2), .rdata1(id_rdata1), .rdata2(id_rdata2)
  );

  // ID/EX
  logic [31:0] id_ex_pc, id_ex_rs1_val, id_ex_rs2_val, id_ex_imm;
  logic [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;
  logic [2:0]  id_ex_funct3;
  logic [3:0]  id_ex_alu_op;
  logic [1:0]  id_ex_a_sel, id_ex_wb_sel;
  logic        id_ex_b_imm, id_ex_reg_write, id_ex_mem_read, id_ex_mem_write;
  logic        id_ex_is_branch, id_ex_is_jal, id_ex_is_jalr, id_ex_valid;

  // load-use hazard: the instruction in EX is a load whose destination ID needs right now
  assign stall_if_id = id_ex_valid && id_ex_mem_read && id_ex_rd != 5'd0 &&
                       ((id_uses_rs1 && id_rs1 == id_ex_rd) || (id_uses_rs2 && id_rs2 == id_ex_rd));

  always_ff @(posedge clk) begin
    if (rst || flush_branch || stall_if_id || !if_id_valid) begin  // bubble
      id_ex_valid <= 1'b0; id_ex_reg_write <= 1'b0; id_ex_mem_read <= 1'b0; id_ex_mem_write <= 1'b0;
      id_ex_is_branch <= 1'b0; id_ex_is_jal <= 1'b0; id_ex_is_jalr <= 1'b0; id_ex_rd <= 5'd0;
      id_ex_rs1 <= 5'd0; id_ex_rs2 <= 5'd0;
    end else begin
      id_ex_valid <= 1'b1;
      id_ex_pc <= if_id_pc; id_ex_rs1_val <= id_rdata1; id_ex_rs2_val <= id_rdata2; id_ex_imm <= id_imm;
      id_ex_rs1 <= id_uses_rs1 ? id_rs1 : 5'd0; id_ex_rs2 <= id_uses_rs2 ? id_rs2 : 5'd0; id_ex_rd <= id_rd;
      id_ex_funct3 <= id_funct3; id_ex_alu_op <= id_alu_op; id_ex_a_sel <= id_a_sel; id_ex_wb_sel <= id_wb_sel;
      id_ex_b_imm <= id_b_imm; id_ex_reg_write <= id_reg_write; id_ex_mem_read <= id_mem_read;
      id_ex_mem_write <= id_mem_write; id_ex_is_branch <= id_is_branch; id_ex_is_jal <= id_is_jal;
      id_ex_is_jalr <= id_is_jalr;
    end
  end

  // ------------------------------------------------------------------ EX
  // EX/MEM and MEM/WB registers (declared here because forwarding reads them)
  logic [31:0] ex_mem_alu, ex_mem_store, ex_mem_pc4;
  logic [4:0]  ex_mem_rd;
  logic [2:0]  ex_mem_funct3;
  logic [1:0]  ex_mem_wb_sel;
  logic        ex_mem_reg_write, ex_mem_mem_read, ex_mem_mem_write, ex_mem_valid;

  logic [1:0]  fwd_a, fwd_b;
  logic [31:0] ex_mem_fwd_value, ex_rs1, ex_rs2, ex_a, ex_b, ex_alu_y, ex_pc4;

  // value the EX/MEM instruction will write back (loads are excluded: covered by the load-use stall)
  assign ex_mem_fwd_value = (ex_mem_wb_sel == WB_PC4) ? ex_mem_pc4 : ex_mem_alu;

  always_comb begin
    fwd_a = FWD_NONE;
    if (ex_mem_valid && ex_mem_reg_write && ex_mem_rd != 5'd0 && ex_mem_rd == id_ex_rs1)  fwd_a = FWD_MEM;
    else if (wb_reg_write && wb_rd != 5'd0 && wb_rd == id_ex_rs1)                           fwd_a = FWD_WB;
    fwd_b = FWD_NONE;
    if (ex_mem_valid && ex_mem_reg_write && ex_mem_rd != 5'd0 && ex_mem_rd == id_ex_rs2)  fwd_b = FWD_MEM;
    else if (wb_reg_write && wb_rd != 5'd0 && wb_rd == id_ex_rs2)                           fwd_b = FWD_WB;
  end

  assign ex_rs1 = (fwd_a == FWD_MEM) ? ex_mem_fwd_value : (fwd_a == FWD_WB) ? wb_value : id_ex_rs1_val;
  assign ex_rs2 = (fwd_b == FWD_MEM) ? ex_mem_fwd_value : (fwd_b == FWD_WB) ? wb_value : id_ex_rs2_val;

  assign ex_a = (id_ex_a_sel == A_PC) ? id_ex_pc : (id_ex_a_sel == A_ZERO) ? 32'b0 : ex_rs1;
  assign ex_b = id_ex_b_imm ? id_ex_imm : ex_rs2;
  assign ex_pc4 = id_ex_pc + 32'd4;

  alu u_alu (.op(id_ex_alu_op), .a(ex_a), .b(ex_b), .y(ex_alu_y));

  // branch / jump resolution
  logic ex_take;
  always_comb begin
    case (id_ex_funct3)
      3'b000:  ex_take = (ex_rs1 == ex_rs2);                    // BEQ
      3'b001:  ex_take = (ex_rs1 != ex_rs2);                    // BNE
      3'b100:  ex_take = ($signed(ex_rs1) <  $signed(ex_rs2));  // BLT
      3'b101:  ex_take = ($signed(ex_rs1) >= $signed(ex_rs2));  // BGE
      3'b110:  ex_take = (ex_rs1 <  ex_rs2);                    // BLTU
      3'b111:  ex_take = (ex_rs1 >= ex_rs2);                    // BGEU
      default: ex_take = 1'b0;
    endcase
  end

  assign flush_branch = id_ex_valid && ((id_ex_is_branch && ex_take) || id_ex_is_jal || id_ex_is_jalr);
  assign redirect_pc  = id_ex_is_jalr ? ((ex_rs1 + id_ex_imm) & ~32'd1) : (id_ex_pc + id_ex_imm);

  always_ff @(posedge clk) begin
    if (rst || !id_ex_valid) begin
      ex_mem_valid <= 1'b0; ex_mem_reg_write <= 1'b0; ex_mem_mem_read <= 1'b0; ex_mem_mem_write <= 1'b0;
      ex_mem_rd <= 5'd0;
    end else begin
      ex_mem_valid <= 1'b1;
      ex_mem_alu <= ex_alu_y; ex_mem_store <= ex_rs2; ex_mem_pc4 <= ex_pc4; ex_mem_rd <= id_ex_rd;
      ex_mem_funct3 <= id_ex_funct3; ex_mem_wb_sel <= id_ex_wb_sel; ex_mem_reg_write <= id_ex_reg_write;
      ex_mem_mem_read <= id_ex_mem_read; ex_mem_mem_write <= id_ex_mem_write;
    end
  end

  // ------------------------------------------------------------------ MEM
  logic [1:0]  byte_off;
  logic [31:0] load_value;

  assign byte_off   = ex_mem_alu[1:0];
  assign dmem_addr  = {ex_mem_alu[31:2], 2'b00};
  assign dmem_re    = ex_mem_valid && ex_mem_mem_read;
  assign dmem_we    = ex_mem_valid && ex_mem_mem_write;

  // store: replicate the byte/half into every lane, enable only the addressed lanes
  always_comb begin
    case (ex_mem_funct3[1:0])
      2'b00:   begin dmem_wdata = {4{ex_mem_store[7:0]}};  dmem_wstrb = 4'b0001 << byte_off; end
      2'b01:   begin dmem_wdata = {2{ex_mem_store[15:0]}}; dmem_wstrb = byte_off[1] ? 4'b1100 : 4'b0011; end
      default: begin dmem_wdata = ex_mem_store;            dmem_wstrb = 4'b1111; end
    endcase
  end

  // load: pick the addressed byte/half and sign- or zero-extend
  logic [7:0]  ld_byte;
  logic [15:0] ld_half;
  assign ld_byte = dmem_rdata[8*byte_off +: 8];
  assign ld_half = byte_off[1] ? dmem_rdata[31:16] : dmem_rdata[15:0];

  always_comb begin
    case (ex_mem_funct3)
      3'b000:  load_value = {{24{ld_byte[7]}}, ld_byte};    // LB
      3'b001:  load_value = {{16{ld_half[15]}}, ld_half};   // LH
      3'b100:  load_value = {24'b0, ld_byte};               // LBU
      3'b101:  load_value = {16'b0, ld_half};               // LHU
      default: load_value = dmem_rdata;                     // LW
    endcase
  end

  // MEM/WB
  logic        mem_wb_valid;
  always_ff @(posedge clk) begin
    if (rst || !ex_mem_valid) begin
      mem_wb_valid <= 1'b0; wb_reg_write <= 1'b0; wb_rd <= 5'd0;
    end else begin
      mem_wb_valid <= 1'b1;
      wb_reg_write <= ex_mem_reg_write;
      wb_rd        <= ex_mem_rd;
      wb_value     <= (ex_mem_wb_sel == WB_MEM) ? load_value :
                      (ex_mem_wb_sel == WB_PC4) ? ex_mem_pc4 : ex_mem_alu;
    end
  end

  // ------------------------------------------------------------------ counters
  always_ff @(posedge clk) begin
    if (rst) begin
      cycle_count <= 32'b0; instret_count <= 32'b0; illegal_instr <= 1'b0;
    end else begin
      cycle_count <= cycle_count + 32'd1;
      if (mem_wb_valid) instret_count <= instret_count + 32'd1;
      if (if_id_valid && id_illegal && !flush_branch) illegal_instr <= 1'b1;
    end
  end

endmodule
