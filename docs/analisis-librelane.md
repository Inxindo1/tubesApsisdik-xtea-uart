# Analisis Hasil LibreLane (SKY130A, sky130_fd_sc_hd)

Desain: `xtea_stream` (membungkus `xtea_core`). Dua run: `run20ns` (CLOCK_PERIOD 20 ns, 50 MHz) dan `run30ns` (30 ns, 33,3 MHz). Sumber angka: `librelane/runs/<run>/final/metrics.json`. Seluruh flow selesai (Stage 80/80, "Flow complete").

## Ringkasan perbandingan

| Metrik | run20ns | run30ns |
|---|---|---|
| Clock | 50 MHz | 33,3 MHz |
| Jumlah instance | 6677 | 6713 |
| Area instance | 37488,5 um2 | 37488,5 um2 |
| Area die | 44289,9 um2 | 44289,9 um2 |
| Daya total (estimasi) | 1,132 mW | 0,744 mW |
| Wirelength (route) | 59064 um | 56419 um |
| Setup WS terburuk | -0,950 ns (max_ss_100C_1v60) | +4,321 ns (max_ss_100C_1v60) |
| Setup WS nominal tt | +9,453 ns | +17,509 ns |
| Setup violation (total) | 10 | 0 |
| Hold WS terburuk | +0,106 ns (min_ff_n40C_1v95) | +0,106 ns (min_ff_n40C_1v95) |
| Hold violation | 0 | 0 |
| DRC routing akhir | 0 | 0 |
| DRC Magic | 0 | 0 |
| LVS error | 0 | 0 |
| Antenna violation | 0 | 0 |

## Analisis

1. **Timing.** Di 20 ns setup gagal hanya di corner lambat ss_100C_1v60 (WS -0,950 ns; 10 pelanggaran: nom 3, min 2, max 5). Corner tt dan ff lolos dengan margin besar. Jalur kritis di corner ss kira-kira 20 + 0,95 = 20,95 ns (~47,7 MHz), sedangkan di tt kira-kira 20 - 9,36 = 10,6 ns. Ini sesuai prediksi di Bab III: satu putaran penuh XTEA per clock (dua setengah-putaran berantai plus penjumlahan 32 bit) membuat jalur kombinasional panjang. Di 30 ns semua corner lolos (WS terburuk +4,32 ns, jalur kritis ss kira-kira 25,7 ns). Konfigurasi yang dipakai sebagai hasil utama: **30 ns**.
2. **Hold.** Tidak ada pelanggaran di kedua run. WS terburuk +0,106 ns pada corner ff, wajar karena jalur register-ke-register pendek di corner cepat.
3. **Daya.** Turun dari 1,13 mW ke 0,74 mW saat clock diperlambat (daya dinamis sebanding frekuensi). Ini estimasi OpenROAD tanpa aktivitas switching nyata, jadi dipakai untuk perbandingan relatif.
4. **Area.** Area instance sama (37488,5 um2) di kedua run; jumlah instance berbeda tipis (6677 vs 6713) akibat perbaikan timing/buffer yang berbeda. Die 44289,9 um2 (sekitar 0,044 mm2).
5. **Signoff fisik.** DRC router sempat 826 pelanggaran di iterasi awal lalu konvergen ke 0 (run20ns: 826, 344, 259, 1, 0; run30ns: 532, 173, 143, 0). Magic DRC = 0, LVS = 0, antenna = 0 (run20ns memakai 1 diode antena).
6. **Warning yang muncul** (tidak menggagalkan flow): SDC fallback (PNR_SDC_FILE/SIGNOFF_SDC_FILE belum didefinisikan), VSRC_LOC_FILES (IR drop, abaikan karena bukan chip top-level), threshold wire length tidak diset, STA-1140 (library sudah ada), DRT-0349 (LEF58 mcon dilewati), Max Slew dan Max Cap di beberapa corner, serta 2 floating nets (RSZ-0020). Log langkah 32 (`openroad-repairdesignpostgpl`) menunjukkan kedua net itu adalah `VGND` dan `VPWR`, yaitu rel ground dan power yang belum tersambung ke sumber pada tahap placement karena VSRC tidak didefinisikan. Ini warning standar flow, bukan cacat desain; LVS = 0 dan DRC = 0 mendukung hal ini.
7. **Perbaikan otomatis pada langkah 32 (run30ns).** OpenROAD menemukan 38 pelanggaran slew dan 16 pelanggaran fanout, meresize 8 instance, dan menyisipkan 160 buffer di 44 net; hitungan pelanggaran pada iterasi akhir menjadi 0 pada tabel log.

## Dampak ke desain

- Clock ASIC yang terbukti lolos: 30 ns (33,3 MHz). Untuk UART 115200 baud, CLKS_PER_BIT = 33,33 MHz / 115200 = 289 (dibulatkan). Versi FPGA di 50 MHz memakai 434.
- Alternatif jika ingin 50 MHz di semua corner: pecah satu putaran menjadi dua clock (64 siklus), atau coba 25 ns.
- Throughput tidak terpengaruh nyata karena UART mendominasi waktu (lihat Bab III, Tabel 3.6).

## Langkah lanjutan

- Setelah `uart_xtea_top` jadi, jalankan ulang flow dengan DESIGN_NAME top.

## Gambar layout

LibreLane otomatis merender layout akhir ke `final/render/xtea_stream.png`. Salinan run 30 ns ada di `docs/figures/09-layout-run30ns.png` (die sekitar 44290 um2, 6713 instance, routing metal berlapis). Gambar ini dipakai sebagai Gambar layout akhir pada Bab V.
