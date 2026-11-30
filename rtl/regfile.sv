// 32 x 32-bit register file: 2 asynchronous read ports, 1 synchronous write port. x0 is hard-wired to 0.
// Write-through bypass: a register written in WB this cycle is read back by ID in the same cycle,
// which removes the classic "write in first half / read in second half" hazard.
module regfile (
  input  logic        clk,
  input  logic        we,
  input  logic [4:0]  waddr,
  input  logic [31:0] wdata,
  input  logic [4:0]  raddr1,
  input  logic [4:0]  raddr2,
  output logic [31:0] rdata1,
  output logic [31:0] rdata2
);
  logic [31:0] regs [1:31];

  always_ff @(posedge clk) begin
    if (we && waddr != 5'd0) regs[waddr] <= wdata;
  end

  always_comb begin
    if (raddr1 == 5'd0)                rdata1 = 32'b0;
    else if (we && waddr == raddr1)    rdata1 = wdata;
    else                               rdata1 = regs[raddr1];
    if (raddr2 == 5'd0)                rdata2 = 32'b0;
    else if (we && waddr == raddr2)    rdata2 = wdata;
    else                               rdata2 = regs[raddr2];
  end
endmodule
