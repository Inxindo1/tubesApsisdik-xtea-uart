# BAB V HASIL IMPLEMENTASI ASIC DENGAN LIBRELANE

## 5.1 Setup Eksperimen

Implementasi fisik dilakukan dengan LibreLane (flow Classic, OpenROAD, Yosys, Magic, KLayout, Netgen) pada PDK SKY130A dengan pustaka sel `sky130_fd_sc_hd`. Modul yang diimplementasikan adalah `xtea_stream` yang membungkus `xtea_core`. Konfigurasi dibuat minimal agar semua parameter lain memakai nilai bawaan flow, yaitu `DESIGN_NAME` = `xtea_stream`, `VERILOG_FILES` = `../src/*.sv`, `CLOCK_PORT` = `clk`, dan `FP_CORE_UTIL` = 50 (bawaan). Dua percobaan dijalankan dengan perbedaan hanya pada periode clock, seperti terlihat pada Tabel 5.1.

Tabel 5.1 Konfigurasi run LibreLane

| Run | File konfigurasi | CLOCK_PERIOD | Frekuensi | Perintah |
|---|---|---|---|---|
| run20ns | `config.json` | 20 ns | 50 MHz | `librelane --run-tag run20ns config.json` |
| run30ns | `config_30ns.json` | 30 ns | 33,3 MHz | `librelane --run-tag run30ns config_30ns.json` |

Kedua run menyelesaikan seluruh tahap flow (sintesis, floorplan, placement, CTS, routing, signoff) dan berakhir dengan pesan `Flow complete`. File `error.log` pada kedua run kosong. Seluruh hasil tersimpan di `librelane/runs/`.

## 5.2 Hasil Sintesis dan Fisik

Tabel 5.2 Ringkasan hasil fisik (sumber: `final/metrics.json`)

| Metrik | run20ns | run30ns |
|---|---|---|
| Jumlah instance (termasuk tap dan fill) | 6677 | 6713 |
| Area instance (um2) | 37488,5 | 37488,5 |
| Area die (um2) | 44289,9 | 44289,9 |
| Utilisasi instance | 63,4 % | 62,9 % |
| Sel sekuensial (flip-flop) | n/a | 176 |
| Wirelength hasil routing (um) | 59064 | 56419 |
| Daya total estimasi (mW) | 1,132 | 0,744 |

Rincian kelas sel pada run30ns: 176 sel sekuensial, 1393 sel kombinasional multi-input, 40 inverter, 8 buffer, 307 buffer perbaikan timing, 65 buffer clock, 511 sel tap, dan 4213 sel pengisi (fill). Nilai area instance memuat sel tap dan fill, sehingga angka area sel logika murni lebih kecil. Angkanya identik pada kedua run karena sel tap dan fill mengikuti luas die yang sama. Daya pada run30ns terdiri atas 0,579 mW daya internal, 0,165 mW daya switching, dan daya bocor yang dapat diabaikan (sekitar 4,2e-5 mW). Angka daya adalah estimasi OpenROAD tanpa aktivitas switching dari simulasi, sehingga dipakai untuk perbandingan relatif, bukan nilai absolut.

## 5.3 Analisis Timing

Tabel 5.3 Setup dan hold worst slack per corner (ns)

| Corner | Setup WS run20ns | Setup WS run30ns | Hold WS run20ns | Hold WS run30ns |
|---|---|---|---|---|
| nom_tt_025C_1v80 | +9,453 | +17,509 | +0,320 | +0,318 |
| nom_ss_100C_1v60 | -0,737 | +4,613 | +0,863 | +0,893 |
| nom_ff_n40C_1v95 | +13,294 | +21,711 | +0,108 | +0,107 |
| max_ss_100C_1v60 | -0,950 | +4,321 | +0,869 | +0,897 |
| Terburuk (semua corner) | -0,950 | +4,321 | +0,106 | +0,106 |

Pada periode 20 ns, setup gagal pada ketiga corner lambat (ss, 100 derajat Celsius, 1,60 V) dengan total 10 pelanggaran dan WS terburuk -0,950 ns pada `max_ss_100C_1v60`. Corner tt dan ff lolos dengan margin besar. Jalur kritis di corner ss sekitar 20 + 0,95 = 20,95 ns (sekitar 47,7 MHz), sedangkan pada corner tt sekitar 20 - 9,36 = 10,6 ns. Kondisi ini sesuai dengan estimasi risiko pada Bab III, yaitu satu putaran XTEA penuh per siklus clock memiliki jalur kombinasional panjang (88 level logika menurut `ltp` Yosys). Pada periode 30 ns seluruh corner lolos dengan WS terburuk +4,321 ns dan nol pelanggaran setup. Tidak ada pelanggaran hold pada kedua run (WS terburuk +0,106 ns pada corner ff). Skew clock terburuk sekitar 0,28 ns (setup) dan -0,34 ns (hold) pada kedua run.

Kesimpulannya, 30 ns (33,3 MHz) dipilih sebagai konfigurasi utama ASIC. Konsekuensinya pada UART, nilai `CLKS_PER_BIT` untuk 115200 baud menjadi 33,33 MHz / 115200, dibulatkan menjadi 289, berbeda dengan versi FPGA 50 MHz yang memakai 434.

## 5.4 Signoff Fisik

Tabel 5.4 Hasil signoff

| Pemeriksaan | run20ns | run30ns |
|---|---|---|
| DRC routing akhir (OpenROAD) | 0 | 0 |
| DRC Magic | 0 | 0 |
| LVS (Netgen) | 0 error | 0 error (`Circuits match uniquely`) |
| Antenna violation | 0 | 0 |
| Pelanggaran setup | 10 | 0 |
| Pelanggaran hold | 0 | 0 |
| IR drop terburuk | n/a | 0,174 mV (dari 1,8 V) |

DRC router konvergen dari 826 pelanggaran pada iterasi awal menjadi 0 pada run20ns (826, 344, 259, 1, 0) dan dari 532 menjadi 0 pada run30ns (532, 173, 143, 0), yang merupakan perilaku normal detailed routing. Pemeriksaan LVS menyatakan netlist hasil layout identik dengan netlist sintesis. Run20ns memerlukan satu diode antena, sedangkan run30ns tidak.

## 5.5 Analisis Warning

Warning yang muncul tidak menggagalkan flow. Pertama, `PNR_SDC_FILE` dan `SIGNOFF_SDC_FILE` belum didefinisikan sehingga flow memakai SDC generik berbasis `CLOCK_PERIOD`. Kedua, `VSRC_LOC_FILES` tidak diberikan sehingga analisis IR drop kurang akurat, yang dapat diabaikan karena desain bukan chip top-level. Ketiga, `RSZ-0020` melaporkan dua floating net, yaitu `VGND` dan `VPWR`, karena rel daya belum tersambung ke sumber saat tahap placement; LVS dan DRC bersih sehingga ini bukan cacat desain. Keempat, `STA-1140` dan `DRT-0349` adalah peringatan bawaan alat tentang pustaka yang dimuat ulang dan aturan LEF58 pada layer `mcon`. Kelima, Max Slew dan Max Cap dilaporkan pada beberapa corner; pada langkah `repairdesignpostgpl` OpenROAD menemukan 38 pelanggaran slew dan 16 pelanggaran fanout, menyisipkan 160 buffer pada 44 net, dan meresize 8 instance, namun pelanggaran slew dan cap pada beberapa corner masih tercatat di akhir flow dan perlu dicatat sebagai keterbatasan. Terakhir, `Checker.SetupViolations` hanya muncul pada run20ns.

## 5.6 Layout Akhir

LibreLane merender layout akhir secara otomatis. Gambar 5.1 menunjukkan hasil run30ns.

![Gambar 5.1 Layout akhir xtea_stream pada SKY130A (run30ns)](figures/09-layout-run30ns.png){width=70%}

## 5.7 Pembahasan

Hasil menunjukkan bahwa arsitektur satu putaran per clock memenuhi timing pada 33,3 MHz di seluruh corner PVT, dengan margin 4,3 ns pada corner terburuk. Menaikkan frekuensi ke 50 MHz tidak aman di ASIC tanpa mengubah arsitektur, misalnya dengan memecah satu putaran menjadi dua setengah-putaran (64 siklus per blok). Perubahan itu hampir tidak memengaruhi throughput sistem karena waktu satu blok didominasi UART (sekitar 1,39 ms per blok pada 115200 baud, sedangkan enkripsi hanya sekitar 1 us). Daya turun sekitar 34 % saat clock diperlambat dari 50 ke 33,3 MHz, sejalan dengan hubungan daya dinamis terhadap frekuensi. Area die identik pada kedua run karena ukuran die ditentukan oleh utilisasi inti 50 % dari luas sel hasil sintesis.

Keterbatasan hasil ini: (1) run dilakukan pada `xtea_stream` saja, belum pada top-level `uart_xtea_top` yang memuat UART RX/TX; (2) daya adalah estimasi tanpa aktivitas switching nyata; (3) SDC memakai konstrain generik tanpa input/output delay. Ketiganya akan diperbarui setelah top-level lengkap tersedia.
