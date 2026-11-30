// Minimal SoC: core + unified dual-port RAM + memory-mapped I/O.
//
// Memory map
//   0x0000_0000 .. RAM_BYTES-1   RAM (code + data + stack), loaded from a hex file in simulation
//   0x1000_0000  UART_TX   (W)   write a byte: it is sent to the console (simulation) / uart_* port
//   0x1000_0004  TOHOST    (W)   end of program: 1 = pass, (n << 1) | 1 = test n failed
//   0x1000_0008  CYCLE     (R)   cycle counter
//   0x1000_000C  INSTRET   (R)   retired-instruction counter
module soc #(
  parameter int    RAM_BYTES = 65536,
  parameter string HEX_FILE  = ""
) (
  input  logic        clk,
  input  logic        rst,
  output logic        uart_valid,
  output logic [7:0]  uart_data,
  output logic        tohost_valid,
  output logic [31:0] tohost_data,
  output logic        illegal_instr,
  output logic [31:0] cycle_count,
  output logic [31:0] instret_count
);
  localparam int WORDS = RAM_BYTES / 4;
  localparam int AW    = $clog2(WORDS);

  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata, ram_rdata;
  logic [3:0]  dmem_wstrb;
  logic        dmem_we, dmem_re;

  core u_core (
    .clk(clk), .rst(rst),
    .imem_addr(imem_addr), .imem_rdata(imem_rdata),
    .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata), .dmem_wstrb(dmem_wstrb), .dmem_we(dmem_we),
    .dmem_re(dmem_re), .dmem_rdata(dmem_rdata),
    .cycle_count(cycle_count), .instret_count(instret_count), .illegal_instr(illegal_instr)
  );

  // ------------------------------------------------------------- RAM
  logic [31:0] ram [0:WORDS-1];
  logic        is_ram, is_io;

  initial begin
    if (HEX_FILE != "") $readmemh(HEX_FILE, ram);
  end

  assign is_ram = (dmem_addr < RAM_BYTES);
  assign is_io  = (dmem_addr[31:4] == 28'h1000_000);

  assign imem_rdata = ram[imem_addr[AW+1:2]];
  assign ram_rdata  = ram[dmem_addr[AW+1:2]];

  always_ff @(posedge clk) begin
    if (dmem_we && is_ram) begin
      if (dmem_wstrb[0]) ram[dmem_addr[AW+1:2]][7:0]   <= dmem_wdata[7:0];
      if (dmem_wstrb[1]) ram[dmem_addr[AW+1:2]][15:8]  <= dmem_wdata[15:8];
      if (dmem_wstrb[2]) ram[dmem_addr[AW+1:2]][23:16] <= dmem_wdata[23:16];
      if (dmem_wstrb[3]) ram[dmem_addr[AW+1:2]][31:24] <= dmem_wdata[31:24];
    end
  end

  // ------------------------------------------------------------- I/O
  always_comb begin
    if (is_io) begin
      case (dmem_addr[3:2])
        2'd2:    dmem_rdata = cycle_count;
        2'd3:    dmem_rdata = instret_count;
        default: dmem_rdata = 32'b0;
      endcase
    end else begin
      dmem_rdata = ram_rdata;
    end
  end

  assign uart_valid   = dmem_we && is_io && dmem_addr[3:2] == 2'd0;
  assign uart_data    = dmem_wdata[7:0];
  assign tohost_valid = dmem_we && is_io && dmem_addr[3:2] == 2'd1;
  assign tohost_data  = dmem_wdata;

endmodule
