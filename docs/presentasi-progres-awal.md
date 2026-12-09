# Materi Presentasi Progres Awal — XTEA UART

**Batas presentasi:** rancangan konsep awal, diagram blok, external interface/pinout, dan cara kerja. Tidak membahas RTL detail, waveform, hasil sintesis, maupun layout.

## Slide 1 — Judul
Perancangan Digital Core Enkripsi XTEA melalui UART Berbasis Finite State Machine (FSM) untuk Secure Communication. Tema 01. Target PDK SKY130 (rencana).

## Slide 2 — Tujuan Sistem
Menerima plaintext dari komputer melalui UART, mengumpulkan delapan byte, mengenkripsi satu blok 64-bit dengan XTEA, dan mengirimkan kembali delapan byte ciphertext.

## Slide 3 — Black-box
Alur target: Host PC → UART RX → xtea_stream + xtea_core → UART TX → Host PC. Catatan: UART RX/TX dan top-level belum tersedia pada repository; yang sudah tersedia adalah xtea_core dan xtea_stream.

## Slide 4 — Diagram Blok
Input byte buffer (shift_reg 64-bit dan byte_cnt) → XTEA core (v0, v1, sum, key selector) → output buffer 64-bit. FSM stream dan FSM core mengendalikan prosesnya.

## Slide 5 — Cara Kerja
1. Host mengirim 8 byte plaintext.
2. UART RX (rencana) mengubah serial menjadi byte.
3. xtea_stream mengumpulkan 8 byte menjadi 64-bit.
4. FSM memberi start ke xtea_core.
5. Core menjalankan 32 putaran XTEA.
6. Delapan byte ciphertext dikeluarkan dan dikirim melalui UART TX (rencana).

## Slide 6 — Data XTEA
Blok 64-bit = 8 byte; key 128-bit = 16 byte; ciphertext 64-bit = 8 byte. Core menggunakan 32 putaran dengan DELTA 0x9E3779B9.

## Slide 7 — FSM
FSM xtea_stream: RX_BLOCK → START → ENCRYPT → TX_BLOCK. FSM xtea_core: IDLE → LOAD → ROUND → DONE. Jelaskan kondisi transisi: byte ke-8, core_done, dan out_ready.

## Slide 8 — External Interface
Interface xtea_stream yang ada: clk, rst_n, in_valid, in_data[7:0], out_valid, out_data[7:0], out_ready. Total width port 21 bit (12 input + 9 output); ini bukan pemetaan nomor pin fisik board.

## Slide 9 — Pinout Eksternal UART yang Direncanakan
Top-level konseptual: clk, rst_n, uart_rx (input), uart_tx (output). Nomor pin, board, baud rate, dan frame format masih harus ditetapkan. Hindari mengklaim pin mapping sudah ada.

## Slide 10 — Progres dan Langkah Berikutnya
Sudah ada: core, stream controller, golden model, testbench dan test vector, config LibreLane awal. Berikutnya: jalankan TB simpan PASS/FAIL/VCD; implementasikan UART RX/TX dan top-level; tentukan board serta pinout; lengkapi FPGA wrapper; lanjutkan LibreLane dan analisis PPA/DRC/LVS.

## Catatan Presenter
- Tegaskan bahwa xtea_stream adalah byte-stream controller, bukan UART transceiver.
- CLOCK_PERIOD 20 ns pada config.json adalah constraint awal, bukan bukti Fmax 50 MHz.
- Key stream saat ini adalah parameter tetap 128'h000102030405060708090a0b0c0d0e0f; belum ada pengaturan key via UART.
- Jangan menyebut FPGA demo, DRC/LVS, atau hasil PPA sudah berhasil sebelum bukti tersedia.
