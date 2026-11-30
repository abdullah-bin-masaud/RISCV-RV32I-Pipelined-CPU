// Testbench: loads a program, runs until it writes TOHOST, prints UART output and a one-line result.
//   +hex=<file>        program image ($readmemh words)
//   +max_cycles=<n>    timeout (default 2,000,000)
//   +trace             print every retired write-back (debug)
//   +vcd               dump waveforms to build/wave.vcd (open with GTKWave)
`timescale 1ns/1ps
module tb_soc;
  logic clk = 1'b0;
  logic rst = 1'b1;
  logic uart_valid, tohost_valid, illegal;
  logic [7:0]  uart_data;
  logic [31:0] tohost_data, cycles, instret;
  integer max_cycles;
  string hex;

  soc #(.RAM_BYTES(65536), .HEX_FILE("")) dut (
    .clk(clk), .rst(rst), .uart_valid(uart_valid), .uart_data(uart_data), .tohost_valid(tohost_valid),
    .tohost_data(tohost_data), .illegal_instr(illegal), .cycle_count(cycles), .instret_count(instret)
  );

  always #5 clk = ~clk;

  initial begin
    if (!$value$plusargs("hex=%s", hex)) begin
      $display("RESULT ERROR no +hex=<file>");
      $finish;
    end
    if (!$value$plusargs("max_cycles=%d", max_cycles)) max_cycles = 2000000;
    $readmemh(hex, dut.ram);
    if ($test$plusargs("vcd")) begin
      $dumpfile("build/wave.vcd");
      $dumpvars(0, tb_soc);
    end
    repeat (3) @(posedge clk);
    rst = 1'b0;
  end

  always @(posedge clk) begin
    if (!rst) begin
      if (uart_valid) $write("%c", uart_data);
      if (tohost_valid) begin
        if (tohost_data == 32'd1)
          $display("\nRESULT PASS cycles=%0d instret=%0d", cycles, instret);
        else
          $display("\nRESULT FAIL test=%0d cycles=%0d", tohost_data >> 1, cycles);
        $finish;
      end
      if (illegal) begin
        $display("\nRESULT ILLEGAL pc_if=%h cycles=%0d", dut.u_core.if_id_pc, cycles);
        $finish;
      end
      if (cycles >= max_cycles) begin
        $display("\nRESULT TIMEOUT cycles=%0d", cycles);
        $finish;
      end
      if ($test$plusargs("trace") && dut.u_core.wb_reg_write && dut.u_core.wb_rd != 0)
        $display("x%0d <= %h", dut.u_core.wb_rd, dut.u_core.wb_value);
    end
  end
endmodule
