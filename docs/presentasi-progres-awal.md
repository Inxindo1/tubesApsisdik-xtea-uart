# Materi Presentasi Progres Awal — XTEA UART

**Format:** satu kelompok, maksimal 15 menit. Isi: rancangan awal, diagram blok, external interface (pinout), dan cara kerja. Tidak membahas kode RTL, hasil sintesis, maupun layout.

Slide final dibuat sebagai deck terpisah (15 slide). Berikut urutan dan alokasi waktunya.

| No | Slide | Isi | Waktu |
|---:|---|---|---:|
| 1 | Judul | Judul, tema 01 Secure Communication, nama kelompok | 0,5 menit |
| 2 | Latar belakang | Kebutuhan, alasan memilih XTEA, tujuan proyek | 1 |
| 3 | Gambaran sistem | PC, uart_rx, chip uart_xtea_top, uart_tx, PC; contoh vektor uji | 1 |
| 4 | XTEA dalam empat angka | 64 bit blok, 128 bit kunci, 32 ronde, DELTA; rumus satu ronde | 1 |
| 5 | Black box IC | Pinout uart_xtea_top: clk, rst_n, uart_rx, uart_tx (+ VDD, VSS) | 1,5 |
| 6 | Diagram blok | uart_rx, xtea_stream, xtea_core, uart_tx; jalur kontrol dan data | 2 |
| 7 | Antarmuka xtea_stream | Tabel port (21 bit) | 0,5 |
| 8 | Antarmuka xtea_core | Tabel port (261 bit) | 0,5 |
| 9 | Cara kerja | Lima langkah dan protokol stop-and-wait | 1 |
| 10 | Waktu proses | UART 694 µs per arah, enkripsi 35 siklus (0,7 µs) | 1 |
| 11 | State diagram | FSM xtea_stream dan xtea_core | 1,5 |
| 12 | Spesifikasi | 50 MHz, 115200 8N1, kunci konstan, SKY130A (usulan) | 1 |
| 13 | Peran dan jadwal | Peran A/B/C dan W11 sampai W16 | 1 |
| 14 | Status | Sudah selesai dan langkah berikutnya | 1 |
| 15 | Penutup | Terima kasih dan tanya jawab | 0,5 |

Total sekitar 15 menit.

## Catatan Presenter
- uart_rx, uart_tx, dan uart_xtea_top masih rencana (kotak putus-putus pada diagram blok). Yang sudah ada di repository adalah xtea_core dan xtea_stream.
- xtea_stream adalah byte-stream controller dengan handshake valid-ready, bukan UART transceiver.
- Clock 50 MHz, 115200 baud, dan 8N1 adalah usulan spesifikasi awal (laporan Bab III, Tabel 3.5). CLOCK_PERIOD 20 ns pada config.json adalah target constraint, bukan hasil pengukuran Fmax.
- Angka waktu proses (694 µs, 1,39 ms, 5,8 KB/s) adalah hasil perhitungan. Angka 35 siklus enkripsi diukur dari simulasi.
- Key saat ini adalah parameter tetap 128'h000102030405060708090a0b0c0d0e0f; belum ada pengaturan key lewat UART.
- Jangan menyebut demo FPGA, DRC/LVS, atau hasil PPA sudah berhasil sebelum bukti tersedia.
- Bukti verifikasi yang boleh disebut: core 105/105, stream 53/53, vektor Go 10/10, lint bersih (log di tb/logs, waveform di tb/waveforms).
