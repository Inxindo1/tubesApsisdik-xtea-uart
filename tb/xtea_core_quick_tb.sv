// Tes cepat core terhadap vectors.txt (format per baris: key plaintext ciphertext, hex).
// Jalankan dari root repo:  iverilog -g2012 -o sim_core tb/xtea_core_quick_tb.sv src/xtea_core.sv && vvp sim_core
`timescale 1ns/1ps
module xtea_core_quick_tb;
  logic         clk = 0, rst_n = 0, start = 0;
  logic [127:0] key;
  logic [63:0]  block_in, block_out;
  logic         busy, done;

  xtea_core dut(.*);
  always #5 clk = ~clk;

  int fd, n, pass_cnt = 0, fail_cnt = 0, waited;
  logic [127:0] k;
  logic [63:0]  pt, ct;

  initial begin
    if ($test$plusargs("dump")) begin
      $dumpfile("xtea_core.vcd");
      $dumpvars(0, xtea_core_quick_tb);
    end
    fd = $fopen("tb/vectors.txt", "r");
    if (fd == 0) begin
      $display("FAIL: tb/vectors.txt tidak ditemukan (jalankan dari root repo)");
      $finish;
    end
    repeat (3) @(posedge clk);
    rst_n = 1;
    repeat (2) @(posedge clk);

    while (!$feof(fd)) begin
      n = $fscanf(fd, "%h %h %h\n", k, pt, ct);
      if (n == 3) begin
        key = k;
        block_in = pt;
        @(posedge clk); start = 1;
        @(posedge clk); start = 0;
        waited = 0;
        while (!done && waited < 100) begin
          @(posedge clk);
          waited++;
        end
        if (done && block_out === ct) pass_cnt++;
        else begin
          fail_cnt++;
          $display("MISMATCH key=%h pt=%h exp=%h got=%h", k, pt, ct, block_out);
        end
        @(posedge clk);
      end
    end
    $fclose(fd);
    if (fail_cnt == 0 && pass_cnt > 0) $display("PASS (%0d vektor)", pass_cnt);
    else $display("FAIL (pass=%0d fail=%0d)", pass_cnt, fail_cnt);
    $finish;
  end
endmodule
