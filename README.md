# tubesApsisdik-xtea-uart

Proyek tugas besar ACK3DAB3 — Aplikasi Sistem Digital dengan tema **Secure Communication**. Rancangan menargetkan enkripsi XTEA pada alur komunikasi UART menggunakan FSM dan digital core yang portable.

## Progres saat ini

### Sudah tersedia
- src/xtea_core.sv: core XTEA untuk blok 64-bit, key 128-bit, dan 32 putaran.
- src/xtea_stream.sv: pengelola byte-stream untuk mengumpulkan 8 byte, memicu core, dan mengeluarkan 8 byte ciphertext.
- tb/xtea_golden.py: model referensi Python.
- tb/xtea_core_quick_tb.sv dan tb/xtea_stream_tb.sv: testbench core dan stream.
- tb/vectors.txt dan tb/vectors_fixedkey.txt: test vector; tb/vectors_go.txt: 10 vektor referensi independen dari Go crypto/xtea.
- tb/run_tests.sh: menjalankan lint dan semua simulasi, menyimpan log ke tb/logs dan waveform ke tb/waveforms. Hasil terakhir: core 105/105 PASS, testbench lengkap core (115 vektor, skenario terarah, coverage FSM penuh, 4/4 mutasi terdeteksi) PASS, stream 53/53 PASS, vektor Go 10/10 PASS, lint Verilator bersih.
- docs/librelane-run.md: panduan run LibreLane, data yang harus dikumpulkan, dan kriteria selesai peran A.
- librelane/config.json: konfigurasi awal DESIGN_NAME=xtea_stream, CLOCK_PORT=clk, CLOCK_PERIOD=20.

### Belum tersedia pada repository saat progres diperiksa
- UART RX dan UART TX.
- Top-level integrasi UART.
- Wrapper FPGA dan pin/timing constraint board.
- Hasil run LibreLane untuk desain ini, GDS, ringkasan DRC/LVS, dan analisis PPA.

**Penting:** xtea_stream saat ini adalah byte-stream controller dengan sinyal valid-ready, bukan UART transceiver. CLOCK_PERIOD=20 ns merupakan target constraint awal, bukan hasil pengukuran Fmax.

## Dokumen progres
- [Laporan progres BAB I–IV](docs/progres-bab-i-iv.md) (versi Word: docs/Laporan-Progres-BAB-I-IV.docx)
- [Folder sumber diagram BAB IV](docs/figures/)
- [Materi presentasi progres awal](docs/presentasi-progres-awal.md)

## Rencana kerja berikutnya
1. Implementasikan UART RX/TX dan top-level integrasi sesuai rancangan Bab IV bagian 4.8.
2. Konfirmasi keputusan spesifikasi awal (Tabel 3.5 di laporan): clock 50 MHz, 115200 baud, 8N1.
3. Tetapkan board FPGA dan pin mapping.
4. Buat wrapper FPGA dan constraint.
5. Lengkapi konfigurasi LibreLane untuk PDK yang dipilih dan simpan hasil analisis.


## Diagram BAB IV
Diagram utama ditampilkan langsung dalam laporan Markdown menggunakan Mermaid. File sumber diagram juga disimpan terpisah di folder docs/figures agar dapat diedit:
- [01-diagram-blok-sistem.mmd](docs/figures/01-diagram-blok-sistem.mmd)
- [02-partisi-datapath-control.mmd](docs/figures/02-partisi-datapath-control.mmd)
- [03-fsm-xtea-core.mmd](docs/figures/03-fsm-xtea-core.mmd)
- [04-fsm-xtea-stream.mmd](docs/figures/04-fsm-xtea-stream.mmd)
- [05-interface-eksternal.mmd](docs/figures/05-interface-eksternal.mmd)
