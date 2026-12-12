// Testbench self-checking lengkap untuk xtea_core:
//  1. vektor dari tb/vectors.txt (105) dan tb/vectors_go.txt (10, referensi independen)
//  2. start diabaikan saat ROUND dan saat DONE
//  3. reset asinkron di tengah enkripsi, lalu enkripsi normal masih benar
//  4. done tepat satu siklus, busy dan done tidak pernah bersamaan
//  5. latensi start-sampai-done tetap
//  6. coverage state dan transisi FSM (semua transisi legal harus terlewati,
//     tidak boleh ada transisi ilegal saat rst_n = 1)
// Jalankan dari root repo:
//   iverilog -g2012 -o sim_core_full tb/xtea_core_tb.sv src/xtea_core.sv && vvp sim_core_full [+dump]
`timescale 1ns/1ps
module xtea_core_tb;
  localparam int EXPECTED_LATENCY = 34;  // siklus dari start naik sampai done = 1

  logic         clk = 0, rst_n = 0, start = 0;
  logic [127:0] key = '0;
  logic [63:0]  block_in = '0, block_out;
  logic         busy, done;

  xtea_core dut(.*);
  always #5 clk = ~clk;

  int errors = 0;
  int total_vec = 0;

  // ---------- coverage FSM ----------
  // encoding enum: IDLE=0 LOAD=1 ROUND=2 DONE=3
  int  tr_cnt [4][4];
  int  illegal_cnt = 0;
  logic [1:0] prev_st;
  logic       prev_ok = 0;
  function automatic string st_name(int i);
    case (i)
      0: return "IDLE";
      1: return "LOAD";
      2: return "ROUND";
      default: return "DONE";
    endcase
  endfunction

  function automatic bit is_legal(int a, int b);
    return (a==0 && b==0) || (a==0 && b==1) || (a==1 && b==2) ||
           (a==2 && b==2) || (a==2 && b==3) || (a==3 && b==0);
  endfunction

  initial for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) tr_cnt[i][j] = 0;

  always @(negedge clk) begin
    if (!rst_n) prev_ok <= 0;
    else begin
      if (prev_ok) begin
        tr_cnt[prev_st][dut.state]++;
        if (!is_legal(prev_st, dut.state)) illegal_cnt++;
      end
      prev_st <= dut.state;
      prev_ok <= 1;
    end
  end

  // ---------- monitor busy/done ----------
  int done_run = 0;
  always @(posedge clk) begin
    if (rst_n) begin
      if (busy && done) begin errors++; $display("ERROR: busy dan done bersamaan @%0t", $time); end
      done_run <= done ? done_run + 1 : 0;
      if (done && done_run >= 1) begin errors++; $display("ERROR: done lebih dari satu siklus @%0t", $time); end
    end
  end

  // ---------- tugas bantu ----------
  task automatic check(input string what, input bit ok);
    if (!ok) begin errors++; $display("ERROR: %s", what); end
  endtask

  // jalankan satu enkripsi, kembalikan jumlah siklus start->done
  task automatic encrypt(input logic [127:0] k, input logic [63:0] p,
                         output logic [63:0] c, output int lat);
    int w;
    key = k; block_in = p;
    @(negedge clk); start = 1;
    @(negedge clk); start = 0;
    lat = 1; w = 0;
    while (!done && w < 100) begin @(negedge clk); lat++; w++; end
    c = block_out;
    @(negedge clk);
  endtask

  task automatic run_file(input string path);
    int fd, n, lat;
    logic [127:0] k;
    logic [63:0]  pt, ct, got;
    int ok, bad;
    ok = 0; bad = 0;
    fd = $fopen(path, "r");
    if (fd == 0) begin
      errors++; $display("ERROR: %s tidak ditemukan (jalankan dari root repo)", path);
    end else begin
    while (!$feof(fd)) begin
      n = $fscanf(fd, "%h %h %h\n", k, pt, ct);
      if (n == 3) begin
        encrypt(k, pt, got, lat);
        if (got === ct && lat == EXPECTED_LATENCY) ok++;
        else begin
          bad++; errors++;
          $display("MISMATCH %s key=%h pt=%h exp=%h got=%h lat=%0d", path, k, pt, ct, got, lat);
        end
      end
    end
    $fclose(fd);
    total_vec += ok + bad;
    $display("%s: %0d lulus, %0d gagal (latensi harus %0d siklus)", path, ok, bad, EXPECTED_LATENCY);
    end
  endtask

  // ---------- skenario ----------
  localparam logic [127:0] K0 = 128'h000102030405060708090a0b0c0d0e0f;
  localparam logic [63:0]  P0 = 64'h4142434445464748;
  localparam logic [63:0]  C0 = 64'h497df3d072612cb5;

  logic [63:0] got, g1;
  int lat, l1, s;

  initial begin
    if ($test$plusargs("dump")) begin
      $dumpfile("xtea_core_full.vcd");
      $dumpvars(0, xtea_core_tb);
      $dumpoff;                       // hanya skenario terarah yang direkam
    end
    repeat (3) @(negedge clk);
    rst_n = 1;
    repeat (2) @(negedge clk);

    // 1. vektor
    run_file("tb/vectors.txt");
    run_file("tb/vectors_go.txt");

    if ($test$plusargs("dump")) $dumpon;

    // 2a. start kedua saat ROUND diabaikan
    key = K0; block_in = P0;
    @(negedge clk); start = 1;
    @(negedge clk); start = 0;
    repeat (10) @(negedge clk);
    start = 1; @(negedge clk); start = 0;
    while (!done) @(negedge clk);
    check("start saat ROUND mengubah hasil", block_out === C0);
    // 2b. start saat DONE diabaikan: core harus kembali IDLE dan tidak mulai lagi
    start = 1; @(negedge clk); start = 0;
    check("start saat DONE memulai enkripsi baru", !busy && !done);
    repeat (3) @(negedge clk);
    check("core tidak kembali IDLE setelah DONE", dut.state == 2'd0);

    // 3. reset asinkron di tengah enkripsi
    key = K0; block_in = P0;
    @(negedge clk); start = 1;
    @(negedge clk); start = 0;
    repeat (12) @(negedge clk);
    check("core harus sedang busy sebelum reset", busy);
    #2 rst_n = 0;                     // asinkron, di antara tepi clock
    #1 check("reset asinkron: state belum IDLE", dut.state == 2'd0 && !busy && !done);
    @(negedge clk); @(negedge clk);
    rst_n = 1;
    repeat (2) @(negedge clk);
    encrypt(K0, P0, got, lat);
    check("hasil salah setelah reset di tengah enkripsi", got === C0);

    // 4. dua enkripsi berurutan dengan kunci dan blok berbeda
    encrypt(128'hffffffffffffffffffffffffffffffff, 64'h0123456789abcdef, got, lat);
    encrypt(K0, P0, g1, l1);
    check("enkripsi kedua setelah kunci lain salah", g1 === C0);

    $dumpoff;
    repeat (3) @(negedge clk);

    // 5. laporan coverage
    $display("");
    $display("Coverage state (jumlah siklus di state):");
    for (int i = 0; i < 4; i++) begin
      s = 0;
      for (int j = 0; j < 4; j++) s += tr_cnt[i][j];
      $display("  %-6s %0d %s", st_name(i), s, (s > 0) ? "" : "  <-- TIDAK TERCAPAI");
      if (s == 0) errors++;
    end
    $display("Coverage transisi (legal):");
    for (int i = 0; i < 4; i++)
      for (int j = 0; j < 4; j++)
        if (is_legal(i, j)) begin
          $display("  %-5s -> %-5s : %0d %s", st_name(i), st_name(j), tr_cnt[i][j],
                   (tr_cnt[i][j] > 0) ? "" : "  <-- TIDAK TERCAPAI");
          if (tr_cnt[i][j] == 0) errors++;
        end
    $display("Transisi ilegal saat rst_n = 1: %0d", illegal_cnt);
    if (illegal_cnt != 0) errors++;

    $display("");
    if (errors == 0) $display("PASS (%0d vektor + skenario terarah + coverage FSM penuh)", total_vec);
    else             $display("FAIL (%0d kesalahan)", errors);
    $finish;
  end
endmodule
