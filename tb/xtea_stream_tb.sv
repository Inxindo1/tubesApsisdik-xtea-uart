// Tes xtea_stream terhadap tb/vectors_fixedkey.txt (kunci tetap), dengan out_ready acak.
// Dari root repo: iverilog -g2012 -o sim_stream tb/xtea_stream_tb.sv src/xtea_stream.sv src/xtea_core.sv && vvp sim_stream
`timescale 1ns/1ps
module xtea_stream_tb;
  logic       clk = 0, rst_n = 0;
  logic       in_valid = 0;
  logic [7:0] in_data = 8'd0;
  logic       out_valid;
  logic [7:0] out_data;
  logic       out_ready = 0;

  xtea_stream dut(.*);
  always #5 clk = ~clk;

  // sinyal masukan digerakkan di negedge agar tidak balapan dengan posedge DUT
  task automatic send_byte(input logic [7:0] b);
    @(negedge clk); in_valid = 1; in_data = b;
    @(negedge clk); in_valid = 0;
  endtask

  // backpressure acak di sisi keluaran
  always @(negedge clk) out_ready <= ($urandom % 2) == 1;

  // monitor: ambil byte saat out_valid && out_ready pada posedge
  logic [63:0] got = 64'd0;
  int          rx_cnt = 0;
  always @(posedge clk) begin
    if (rst_n && out_valid && out_ready) begin
      got    <= {got[55:0], out_data};
      rx_cnt <= rx_cnt + 1;
    end
  end

  int fd, n, i, waited, pass_cnt = 0, fail_cnt = 0;
  logic [127:0] k;
  logic [63:0]  pt, ct;

  initial begin
    if ($test$plusargs("dump")) begin
      $dumpfile("xtea_stream.vcd");
      $dumpvars(0, xtea_stream_tb);
    end
    fd = $fopen("tb/vectors_fixedkey.txt", "r");
    if (fd == 0) begin
      $display("FAIL: tb/vectors_fixedkey.txt tidak ada (dari root repo jalankan: python3 tb/gen_fixedkey.py)");
      $finish;
    end
    repeat (3) @(posedge clk);
    rst_n = 1;
    repeat (2) @(posedge clk);

    while (!$feof(fd)) begin
      n = $fscanf(fd, "%h %h %h\n", k, pt, ct);
      if (n == 3) begin
        got = 64'd0; rx_cnt = 0;
        for (i = 7; i >= 0; i--) send_byte(pt[i*8 +: 8]);
        waited = 0;
        while (rx_cnt < 8 && waited < 400) begin @(posedge clk); waited++; end
        @(posedge clk);
        if (rx_cnt == 8 && got === ct) pass_cnt++;
        else begin
          fail_cnt++;
          $display("MISMATCH pt=%h exp=%h got=%h bytes=%0d", pt, ct, got, rx_cnt);
        end
        repeat (2) @(posedge clk);
      end
    end
    $fclose(fd);
    if (fail_cnt == 0 && pass_cnt > 0) $display("PASS (%0d vektor)", pass_cnt);
    else $display("FAIL (pass=%0d fail=%0d)", pass_cnt, fail_cnt);
    $finish;
  end
endmodule
