# Pembagian Tugas Rinci: Anggota B dan Anggota C

Dokumen ini untuk Anggota B dan C. Bagian A (core, stream, LibreLane) sudah selesai dan tidak dijabarkan lagi. Semua yang dibutuhkan dari A ada di repo: `src/xtea_core.sv`, `src/xtea_stream.sv`, `tb/xtea_golden.py`, `tb/vectors*.txt`, `tb/run_tests.sh`, `docs/analisis-librelane.md`.

Judul bab di bawah (Bab VI dan VII) adalah usulan. Sesuaikan dengan daftar bab di PDF tugas.

## 0. Kontrak antarmuka (wajib sama persis)

Semua modul dan testbench memakai kontrak ini. Kalau ada yang diubah, kabari seluruh tim.

| Hal | Nilai |
|---|---|
| Format serial | 8N1: 1 start bit (0), 8 data bit **LSB dulu**, tanpa parity, 1 stop bit (1). Saat idle jalur bernilai 1 |
| Baud | 115200 |
| `CLKS_PER_BIT` | Parameter. 434 untuk FPGA 50 MHz, 289 untuk ASIC 33,3 MHz |
| Urutan byte | Big-endian. Byte ke-1 yang diterima adalah byte paling signifikan dari blok 64 bit |
| Blok | 8 byte masuk, 8 byte ciphertext keluar |
| Key | Konstan di `xtea_stream` (parameter `KEY`), bawaan `000102030405060708090a0b0c0d0e0f` |
| Alur | Stop-and-wait: host kirim 8 byte, tunggu 8 byte balasan, baru kirim blok berikutnya. Byte yang datang saat core sibuk diabaikan oleh `xtea_stream` |
| Reset | `rst_n` aktif-rendah |
| Nama top-level | `uart_xtea_top` dengan port `clk`, `rst_n`, `uart_rx`, `uart_tx` dan parameter `CLKS_PER_BIT` |

Vektor uji ujung-ke-ujung: byte masuk `41 42 43 44 45 46 47 48` harus menghasilkan byte keluar `49 7d f3 d0 72 61 2c b5` (key `000102...0f`).

Antarmuka `xtea_stream` yang sudah ada (jangan diubah):

```systemverilog
module xtea_stream #(parameter logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f) (
  input  logic clk, rst_n,
  input  logic in_valid,  input logic [7:0] in_data,    // dari uart_rx
  output logic out_valid, output logic [7:0] out_data,  // ke uart_tx
  input  logic out_ready                                // dari uart_tx.in_ready
);
```

Port modul yang harus dibuat B (sesuai Tabel 4.6 dan 4.7 di laporan):

```systemverilog
module uart_rx #(parameter int CLKS_PER_BIT = 434) (
  input  logic clk, rst_n, rx,
  output logic out_valid,            // pulsa 1 siklus saat byte lengkap
  output logic [7:0] out_data
);
module uart_tx #(parameter int CLKS_PER_BIT = 434) (
  input  logic clk, rst_n,
  input  logic in_valid, input logic [7:0] in_data,
  output logic in_ready,             // 1 hanya saat TX_IDLE
  output logic tx                    // 1 saat idle
);
```

Penyambungan di `uart_xtea_top` (tanpa logika tambahan):

```systemverilog
uart_rx  #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (.clk, .rst_n, .rx(uart_rx), .out_valid(rx_valid), .out_data(rx_data));
xtea_stream u_stream (.clk, .rst_n, .in_valid(rx_valid), .in_data(rx_data),
                      .out_valid(tx_valid), .out_data(tx_data), .out_ready(tx_ready));
uart_tx  #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (.clk, .rst_n, .in_valid(tx_valid), .in_data(tx_data), .in_ready(tx_ready), .tx(uart_tx));
```

---

## Anggota B: UART, top-level, FPGA (tanpa board fisik)

### Tugas B1 sampai B4: RTL (letakkan di `src/`)

| No | Tugas | Detail | Selesai bila |
|---|---|---|---|
| B1 | `src/uart_rx.sv` | Sinkronisasi `rx` dengan 2 flip-flop. State: RX_IDLE, RX_START, RX_DATA, RX_STOP. Start bit dicek di **tengah** periode (`CLKS_PER_BIT/2`), lalu tiap bit data diambil di tengah periodenya. Jika start bit ternyata 1 (glitch), kembali ke idle. `out_valid` hanya 1 siklus | Lint bersih, byte `0xA5` dan `0x00` dan `0xFF` terbaca benar |
| B2 | `src/uart_tx.sv` | State: TX_IDLE, TX_START, TX_DATA, TX_STOP. Byte disimpan saat `in_valid && in_ready`. Tiap bit selama tepat `CLKS_PER_BIT` siklus. `in_ready` = 1 hanya saat TX_IDLE. `tx` = 1 saat idle | Lint bersih, satu frame berdurasi tepat 10 x `CLKS_PER_BIT` siklus |
| B3 | `src/uart_xtea_top.sv` | Sambungan seperti kode di atas, `CLKS_PER_BIT` sebagai parameter yang diteruskan ke RX dan TX | Vektor `41..48` menghasilkan `49 7d f3 d0 72 61 2c b5` di simulasi |
| B4 | Lint | `verilator --lint-only -Wall --top-module uart_xtea_top src/*.sv`. Tambahkan perintah ini ke `tb/run_tests.sh` | Tidak ada warning |

Hal yang sering salah:
- `uart_rx.out_valid` harus pulsa 1 siklus, bukan level. `xtea_stream` menghitung satu byte per siklus valid.
- `uart_tx.in_ready` harus turun segera setelah byte diterima, supaya `xtea_stream` tidak mengirim byte yang sama dua kali.
- Pakai reset asinkron aktif-rendah (`always_ff @(posedge clk or negedge rst_n)`) agar sama dengan core.
- Jangan membuat latch (semua keluaran `always_comb` punya nilai bawaan). Jangan memakai fitur yang tidak bisa disintesis.

### Tugas B5 sampai B9: FPGA tanpa perangkat fisik (hanya simulasi dan implementasi)

Tim tidak memakai board fisik. Pengujian FPGA (15%) dikerjakan lewat sintesis ke perangkat FPGA target dan simulasi, tanpa memprogram board. **Konfirmasikan ke dosen** bahwa pendekatan ini diterima untuk komponen Pengujian FPGA, dan tanyakan tool atau perangkat target yang diharapkan (Quartus, Vivado, atau open-source).

| No | Tugas | Detail |
|---|---|---|
| B5 | Pilih perangkat FPGA target dan tool | Pilih satu keluarga perangkat (misalnya Xilinx 7-series, Intel Cyclone, atau Lattice iCE40/ECP5 untuk tool open-source). Catat nama perangkat di laporan sebagai target sintesis, bukan board yang dipakai |
| B6 | Wrapper dan constraint | `fpga/<perangkat>_top.sv` (opsional) dan file constraint clock (`.xdc`, `.sdc`, atau `.lpf`) dengan periode 20 ns. Cukup constraint clock, tanpa pin fisik, karena tidak ada board |
| B7 | Sintesis dan implementasi | Jalankan sintesis dan place-and-route sampai laporan. Simpan di `fpga/reports/`: utilisasi (LUT, FF, carry), timing (WNS dan Fmax), dan daya jika tersedia, beserta screenshot atau file laporan |
| B8 | Simulasi pasca-sintesis | Simulasikan netlist hasil sintesis dengan testbench top-level dari C. Hasilnya harus sama dengan simulasi RTL (`49 7d f3 d0 72 61 2c b5`). Ini menggantikan uji di board sebagai bukti fungsi |
| B9 | Dokumentasi | Catat perintah yang dipakai, versi tool, dan hasilnya supaya bisa diulang. Jika Fmax di bawah 50 MHz, tulis analisisnya dan turunkan clock target (hitung ulang `CLKS_PER_BIT`) |

Jalan tanpa tool vendor (open-source), di Ubuntu: `sudo apt install yosys nextpnr-ice40 nextpnr-ecp5`. Contoh sintesis `xtea_stream` untuk iCE40, lalu place-and-route dengan target clock 50 MHz:

```bash
yosys -p "read_verilog -sv src/*.sv; synth_ice40 -flatten -top uart_xtea_top -json top.json; stat"
nextpnr-ice40 --hx8k --package ct256 --json top.json --freq 50
```

Angka awal dari Claude (hanya sintesis, tanpa place-and-route, `xtea_stream` tanpa UART): iCE40 453 LUT4 dan 172 flip-flop; Xilinx 7-series sekitar 434 LUT dan 172 flip-flop (59 CARRY4); ECP5 468 LUT4 dan 172 flip-flop. Fmax belum diketahui karena butuh place-and-route. Angka final harus diambil ulang dengan `uart_xtea_top`.

Output yang dibutuhkan laporan dari B: tabel utilisasi, Fmax atau WNS, perintah dan versi tool, serta log simulasi pasca-sintesis.

---

## Anggota C: testbench, coverage, perbandingan, laporan

C bisa mulai **tanpa menunggu RTL B**, karena model UART di testbench hanya mengikuti kontrak di atas.

### Tugas C1 sampai C5: verifikasi (letakkan di `tb/`)

| No | Tugas | Detail |
|---|---|---|
| C1 | `tb/uart_rx_tb.sv` | Task `send_byte` yang menggerakkan `rx` dengan timing baud (start, 8 bit LSB dulu, stop). Uji: beberapa nilai byte (`00`, `FF`, `A5`, acak), dua byte berurutan tanpa jeda, glitch pendek di start bit (tidak boleh menghasilkan byte), jalur stop bit yang salah. Cek `out_valid` hanya 1 siklus |
| C2 | `tb/uart_tx_tb.sv` | Terima `tx`, decode per bit di tengah periode, bandingkan dengan byte yang dikirim. Cek `tx` = 1 saat idle, durasi frame tepat 10 x `CLKS_PER_BIT`, `in_ready` turun saat mengirim dan naik lagi sesudahnya |
| C3 | `tb/uart_xtea_top_tb.sv` | Ujung-ke-ujung: kirim 8 byte lewat model serial, tangkap 8 byte balasan, bandingkan dengan `tb/vectors_fixedkey.txt` (key `000102...0f`). Jalankan semua vektor stop-and-wait, termasuk vektor Go di `tb/vectors_go.txt` jika key-nya disesuaikan. Gunakan `CLKS_PER_BIT` kecil (misalnya 16) agar simulasi cepat, dan jalankan **sekali** dengan 434 dan 289 sebagai bukti |
| C4 | Skenario terarah | Byte datang saat core sibuk (harus diabaikan sesuai desain), reset di tengah blok, dua blok berturut-turut, `uart_rx` idle lama. Tulis hasil yang diharapkan di komentar testbench |
| C5 | Coverage dan bukti | Hitung cakupan state dan transisi FSM `uart_rx` dan `uart_tx` (contoh implementasi ada di `tb/xtea_core_tb.sv`). Tambahkan semua TB ke `tb/run_tests.sh`. Simpan log di `tb/logs/` dan `.vcd` di `tb/waveforms/`. Semua testbench harus mencetak `PASS` atau `FAIL` yang jelas |

Opsional (nilai tambah): mutation test sederhana (ubah sampling bit dari tengah ke tepi, ubah urutan bit jadi MSB dulu, ubah stop bit) dan pastikan TB gagal. Simulasi gate-level netlist hasil LibreLane (`librelane/runs/run30ns/final/nl/*.nl.v`) memakai model sel SKY130, bisa dibantu A.

### Tugas C6 sampai C10: perbandingan dan laporan

| No | Tugas | Detail |
|---|---|---|
| C6 | Tabel FPGA vs ASIC (10%) | Satu tabel dengan kolom FPGA dan ASIC. Baris: clock yang dicapai (Fmax FPGA vs 33,3 MHz ASIC), ukuran (LUT/FF vs jumlah sel dan area um2), daya, jumlah pin, waktu proses satu blok, alur kerja dan lama proses, fleksibilitas (bisa diprogram ulang vs tetap), biaya. Data ASIC ada di `docs/analisis-librelane.md`, data FPGA dari laporan sintesis B (utilisasi dan Fmax hasil implementasi, bukan uji di board). Beri satu paragraf analisis: kapan FPGA lebih cocok dan kapan ASIC |
| C7 | Bab VI dan VII | Bab VI: implementasi FPGA dan simulasi (tanpa board fisik; jelaskan alasannya sebagai batasan) dan perbandingan FPGA vs ASIC. Bab VII: kesimpulan dan saran (batasan: key konstan, mode per blok tanpa IV, daya hanya estimasi, run ASIC belum memakai SDC dengan input/output delay) |
| C8 | Pelengkap laporan | Abstrak, daftar isi, daftar gambar dan tabel, daftar pustaka, **pernyataan penggunaan AI** (diwajibkan di PDF), lampiran kode. Gabungkan Bab I sampai V yang sudah ada di `docs/` |
| C9 | Format sesuai aturan PDF | Times New Roman 12, spasi 1,5, margin 4-3-3-3 cm, nomor halaman di bawah tengah, kode pakai Courier New, semua gambar dan tabel bernomor dan dirujuk di teks, minimal 30 halaman pada versi akhir. Bab I sampai V sudah mengikuti format ini (lihat `docs/*.docx`) |
| C10 | Presentasi akhir dan demo (15%) | Perbarui PPT progres: tambah hasil verifikasi, hasil LibreLane, hasil FPGA, dan skenario demo. Latih demo: kirim 8 byte lewat terminal atau skrip dan tampilkan ciphertext yang cocok dengan golden model |

### Tugas C11: kebersihan repo

Struktur wajib: `src/`, `tb/`, `fpga/`, `librelane/`, `docs/`. File `.vcd` dan folder `runs/` harus ada di repo. Cek dengan clone baru (`git clone` ke folder lain) lalu jalankan `bash tb/run_tests.sh`. Perbarui `README.md`.

---

## Urutan kerja dan ketergantungan

1. **Semua:** sepakati kontrak di bagian 0 (terutama urutan byte, clock FPGA, dan board).
2. **Paralel:** B menulis B1 sampai B4. C menulis C1 sampai C3 terhadap kontrak. B juga memilih board dan menyiapkan constraint (B5 sampai B7).
3. **Integrasi:** setelah B3 masuk ke `main`, C menjalankan C3 sampai C5. Perbaiki bug bersama.
4. **A menjalankan ulang LibreLane** dengan `DESIGN_NAME` = `uart_xtea_top` (sekitar 15 menit). Angka di Bab V diperbarui.
5. **B** menyelesaikan B8 dan B9 (FPGA). **C** menyelesaikan C6 sampai C10.
6. **Semua:** cek akhir (C11) dan latihan presentasi.

## Yang disediakan A kapan saja diminta

- Perubahan core jika timing FPGA gagal (setengah-putaran per siklus).
- Run LibreLane untuk top-level dan perbandingan 20 ns, 30 ns, 40 ns.
- Bantuan debug jika hasil `uart_xtea_top` tidak cocok dengan golden model.
- Simulasi gate-level netlist.

## Checklist selesai

- [ ] `uart_rx.sv`, `uart_tx.sv`, `uart_xtea_top.sv` ada di `src/` dan lint bersih
- [ ] Testbench UART RX, TX, dan top-level PASS (log dan VCD tersimpan)
- [ ] Vektor `41..48` menghasilkan `49 7d f3 d0 72 61 2c b5` di simulasi RTL dan pasca-sintesis
- [ ] Laporan utilisasi dan timing FPGA tersimpan di `fpga/reports/`
- [ ] Simulasi pasca-sintesis cocok dengan simulasi RTL
- [ ] Dosen sudah mengonfirmasi simulasi tanpa board diterima
- [ ] Tabel FPGA vs ASIC lengkap
- [ ] Bab VI, VII, abstrak, daftar pustaka, pernyataan AI selesai
- [ ] Format laporan sesuai aturan, minimal 30 halaman
- [ ] PPT akhir dan demo sudah dilatih
