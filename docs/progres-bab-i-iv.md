# Laporan Progres Tugas Besar — XTEA UART (BAB I–IV)

> Dokumen progres awal berdasarkan repository branch main yang diperiksa dan diperbarui pada 9–10 Desember 2026. Bagian yang belum tersedia diberi status rencana/belum tersedia dan tidak diklaim selesai.

## Identitas Proyek
- Mata kuliah: ACK3DAB3 — Aplikasi Sistem Digital
- Tema: 01 — Secure Communication
- Judul: Perancangan Digital Core Enkripsi XTEA Melalui UART Berbasis Finite State Machine (FSM) pada FPGA dan ASIC (LibreLane)
- Algoritma: XTEA, blok 64-bit, kunci 128-bit, 32 putaran
- Target PDK: SKY130 (rencana; perlu dikonfirmasi pada konfigurasi LibreLane final)
- Repository: https://github.com/Inxindo1/tubesApsisdik-xtea-uart

## Catatan Status
Repository sudah memuat src/xtea_core.sv, src/xtea_stream.sv, model referensi Python, testbench, vector, dan konfigurasi LibreLane awal. Log simulasi, log lint, dan waveform VCD sudah tersimpan di tb/logs dan tb/waveforms (lihat Tabel 4.9). UART RX/TX, top-level integrasi UART, wrapper FPGA, pin constraint, dan hasil run LibreLane desain ini belum ada. Diagram sistem akhir di bawah adalah arsitektur target; nilai clock, baud rate, dan format frame pada Bab III bagian 3.9 adalah spesifikasi awal yang diusulkan dan menunggu konfirmasi tim.

---

# BAB I — PENDAHULUAN

## 1.1 Latar Belakang
Komunikasi serial banyak digunakan untuk pertukaran data antara komputer dan perangkat digital karena menggunakan jalur komunikasi yang relatif sederhana. Pada sistem yang mengirimkan data penting, data dapat dilindungi dengan proses enkripsi sebelum diteruskan ke perangkat penerima. Enkripsi pada sisi perangkat keras memungkinkan proses transformasi dilakukan oleh rangkaian digital yang dirancang khusus.

Proyek ini mengambil tema Secure Communication dengan merancang digital core enkripsi XTEA yang diarahkan untuk bekerja pada alur komunikasi UART. XTEA mengolah blok data 64-bit menggunakan kunci 128-bit dan sejumlah putaran transformasi. Core pada repository menerima plaintext 64-bit dan key 128-bit, kemudian menjalankan 32 putaran menggunakan dua register data 32-bit, akumulator sum, pemilih word kunci, dan penghitung putaran.

Data serial perlu dikumpulkan menjadi satu blok 64-bit sebelum dienkripsi. Modul xtea_stream yang tersedia menjalankan fungsi tersebut menggunakan antarmuka valid-ready: delapan byte masukan dikumpulkan, core dipicu, kemudian delapan byte ciphertext dikeluarkan. Pengendalian aliran dan proses inti enkripsi dipisahkan menggunakan dua FSM.

## 1.2 Identifikasi Masalah
- Data serial perlu dikumpulkan menjadi blok sebelum diproses oleh cipher berbasis blok.
- Core membutuhkan pengendali sekuensial untuk memuat data, menjalankan putaran, dan menandai selesainya enkripsi.
- Antarmuka byte perlu mengatur aliran masuk dan keluar agar data tidak hilang saat penerima belum siap.
- Core perlu tetap portable dan tidak bergantung pada primitive khusus vendor.

## 1.3 Rumusan Masalah
1. Bagaimana merancang core XTEA untuk blok 64-bit dan kunci 128-bit dengan 32 putaran?
2. Bagaimana merancang FSM untuk proses enkripsi serta pengumpulan dan pengiriman delapan byte?
3. Bagaimana menentukan antarmuka antara modul UART dan digital core enkripsi?
4. Bagaimana menyusun rancangan portable untuk verifikasi, prototipe FPGA, dan RTL-to-GDSII?

## 1.4 Tujuan
Tujuan disusun mengikuti enam komponen penilaian tugas besar.

1. **Spesifikasi dan desain RTL (20%).** Menyusun spesifikasi dengan target clock, jumlah pin I/O, dan prioritas PPA, serta merancang core XTEA portable (blok 64-bit, key 128-bit, 32 putaran) dengan FSM berbasis enum tanpa latch dan tanpa primitive vendor.
2. **Verifikasi fungsional (15%).** Membuktikan kebenaran RTL melalui testbench self-checking terhadap model referensi Python, lint bersih, dan seluruh state FSM terlewati, dengan log PASS/FAIL dan waveform VCD tersimpan.
3. **Pengujian FPGA (15%).** Menjalankan core melalui wrapper vendor yang berisi pin, constraint, dan PLL bila diperlukan, serta melaporkan resource dan Fmax.
4. **Run LibreLane dan analisis log (25%).** Menjalankan alur RTL-to-GDSII pada PDK terbuka dan menganalisis statistik sel, setup/hold slack, daya, ukuran die/core, DRC, dan LVS.
5. **Perbandingan FPGA dan ASIC (10%).** Menyusun tabel perbandingan resource dan Fmax FPGA terhadap sel, area, timing, dan daya ASIC beserta penjelasan penyebab perbedaannya.
6. **Presentasi dan demo (15%).** Mempresentasikan rancangan, demo FPGA, layout GDS, dan analisis log, dengan setiap anggota menjelaskan bagiannya.

Dokumen progres ini baru mencakup komponen 1 (spesifikasi dan rancangan) serta sebagian komponen 2 (verifikasi core dan stream).

## 1.5 Manfaat
Proyek menjadi sarana penerapan perancangan sistem digital sekuensial, pengolahan data, FSM, dan verifikasi RTL. Pemisahan datapath-control memudahkan analisis dan pengujian. Proyek juga menjadi dasar memahami hubungan spesifikasi RTL, kebutuhan I/O, timing, dan implementasi fisik.

## 1.6 Batasan Masalah
- Fungsi kriptografi yang dirancang adalah enkripsi XTEA; autentikasi pesan dan pertukaran kunci tidak termasuk cakupan saat ini.
- Ukuran plaintext/ciphertext adalah 64-bit (8 byte), sedangkan key 128-bit.
- Core menggunakan 32 putaran.
- xtea_stream menggunakan parameter key tetap 128'h000102030405060708090a0b0c0d0e0f; pengubahan key melalui UART belum dirancang.
- UART RX/TX belum ditemukan, sehingga baud rate, format frame final, dan pinout UART belum ditetapkan.
- Interface xtea_stream berupa in_valid/in_data dan out_valid/out_data/out_ready, bukan sinyal serial UART langsung.
- CLOCK_PERIOD=20 ns pada konfigurasi awal adalah target constraint, bukan hasil pengukuran Fmax.
- Wrapper FPGA, pin mapping, dan hasil implementasi fisik belum tersedia dalam repository.

## 1.7 Sistematika
BAB I membahas pendahuluan; BAB II landasan teori; BAB III spesifikasi; BAB IV perancangan sistem; BAB V implementasi; BAB VI pengujian dan analisis; BAB VII kesimpulan dan saran. Dokumen progres ini dibatasi sampai BAB IV.

---

# BAB II — LANDASAN TEORI

## 2.1 Digital Core dan Alur Desain
Digital core adalah bagian utama sistem digital yang menjalankan fungsi pengolahan data. Perancangan dimulai dari kebutuhan, spesifikasi interface, pembagian datapath-control, RTL, verifikasi, lalu implementasi pada target perangkat. Core portable dipisahkan dari wrapper FPGA yang menyimpan kode spesifik vendor.

## 2.2 Algoritma XTEA
XTEA merupakan block cipher yang memproses blok 64-bit dengan kunci 128-bit yang dibagi menjadi empat word 32-bit. Dalam RTL proyek, block_in[63:32] menjadi v0, block_in[31:0] menjadi v1, dan empat bagian key menjadi k0 sampai k3. Konstanta delta adalah 32'h9E3779B9.

Satu putaran memperbarui v0, menambahkan delta ke sum, lalu memperbarui v1 menggunakan v0 yang sudah diperbarui. Operasi menggunakan shift, XOR, dan penjumlahan modulo 2^32. Pada RTL, satu putaran penuh dilaksanakan per siklus pada state ROUND, selama 32 putaran.

## 2.3 UART
UART merupakan antarmuka serial asynchronous yang tidak menggunakan jalur clock bersama. Pengirim dan penerima perlu sepakat mengenai baud rate dan format frame. Frame umum terdiri atas start bit, data bit, parity opsional, dan stop bit. Format 8N1 dapat dijadikan opsi awal, tetapi belum ditetapkan sebagai spesifikasi final proyek. UART RX/TX yang akan ditambahkan harus menghubungkan serial bitstream dengan byte interface xtea_stream.

## 2.4 FSM
Finite State Machine memiliki sejumlah state terbatas dan berpindah berdasarkan kondisi input. Proyek memiliki dua FSM: xtea_core menggunakan IDLE, LOAD, ROUND, DONE; xtea_stream menggunakan RX_BLOCK, START, ENCRYPT, TX_BLOCK.

## 2.5 Datapath dan Control
Datapath menyimpan dan mengolah data: buffer 64-bit, register v0, v1, sum, pemilih word key, dan penghitung putaran. Control path mengatur kapan data dimuat, operasi dilakukan, penghitung bertambah, dan byte output dinyatakan valid.

## 2.6 SystemVerilog
RTL menggunakan tipe logic, always_comb, always_ff, dan typedef enum. Logika kombinasi untuk next-state dan perhitungan nilai berikutnya ditempatkan pada always_comb, sedangkan register sinkron ditempatkan pada always_ff.

## 2.7 FPGA dan ASIC
FPGA digunakan sebagai target prototipe dan demonstrasi, sedangkan ASIC memerlukan sintesis dan implementasi fisik ke layout. Agar portable, logika inti tidak boleh bergantung pada primitive vendor, PLL, atau pemetaan pin board; kode khusus FPGA ditempatkan pada wrapper.

Arsitektur FPGA terdiri atas array blok logika yang berisi look-up table (LUT) dan flip-flop, jaringan interkoneksi yang dapat diprogram, blok I/O, serta blok khusus seperti block RAM, blok DSP, dan pengelola clock (PLL). Rangkaian kombinasional dipetakan ke LUT, register dipetakan ke flip-flop, dan penjumlahan lebar dapat memakai rantai carry. Laporan implementasi FPGA umumnya menyebutkan jumlah LUT dan flip-flop yang terpakai serta frekuensi maksimum (Fmax) hasil analisis timing. Pada proyek ini block RAM, DSP, dan PLL tidak dipakai di dalam core, sehingga satu RTL yang sama dapat diproses oleh alat FPGA maupun LibreLane.

## 2.8 CMOS dan Sel Standar
Teknologi CMOS membentuk gerbang logika dari pasangan transistor PMOS (jaringan pull-up) dan NMOS (jaringan pull-down) sehingga pada keadaan tetap hanya terdapat arus bocor kecil. Gerbang dasar seperti inverter, NAND, dan NOR disusun dari pasangan tersebut. Pada alur ASIC digital, perancang tidak menggambar transistor satu per satu; sintesis memetakan RTL ke pustaka sel standar, yaitu gerbang logika dan flip-flop yang sudah dirancang dengan tinggi baris seragam sehingga mudah disusun otomatis. Setiap sel memiliki fungsi logika, data timing, data daya, dan layout. Luas desain adalah jumlah luas sel ditambah ruang untuk routing, daya dinamis bergantung pada aktivitas switching, dan daya statis berasal dari arus bocor. Karena itu jumlah dan jenis sel menjadi indikator utama area dan daya yang dibaca dari log sintesis.

## 2.9 PDK SKY130
PDK menyediakan model teknologi, aturan desain, dan pustaka sel standar untuk implementasi fisik. SKY130 merupakan salah satu PDK terbuka yang dapat digunakan pada alur desain digital. Penggunaan SKY130 pada proyek ini merupakan target awal dan perlu dikonfirmasi dalam konfigurasi flow final.

## 2.10 RTL-to-GDSII dengan LibreLane
Alur RTL-to-GDSII mencakup pemeriksaan RTL, sintesis, floorplanning, placement, clock-tree synthesis, routing, pemeriksaan timing, dan pemeriksaan fisik. Metrik yang perlu dianalisis meliputi statistik sel, area, setup/hold slack, jalur kritis, daya, ukuran die/core, DRC, dan LVS. Hasil run untuk desain ini belum tersedia dalam repository.

## 2.11 Golden Model dan Verifikasi
File tb/xtea_golden.py menyediakan model referensi enkripsi/dekripsi, self-test round-trip, dan generator vector. Testbench xtea_core_quick_tb.sv dan xtea_stream_tb.sv membandingkan keluaran RTL dengan ciphertext referensi. Hasil eksekusi (log PASS/FAIL dan waveform VCD) disimpan di tb/logs dan tb/waveforms sebagai bukti, dan model referensi diverifikasi silang dengan vektor uji dari implementasi independen (Tabel 4.9).

---

# BAB III — SPESIFIKASI SISTEM

## 3.1 Deskripsi Umum
Sistem target menerima plaintext dari komputer melalui UART, mengumpulkan delapan byte menjadi blok 64-bit, menjalankan enkripsi XTEA, lalu mengirim ciphertext kembali melalui UART. Core pemrosesan dibuat portable; UART RX/TX ditempatkan pada wrapper komunikasi. Saat ini repository baru berisi xtea_core dan xtea_stream; interface UART belum tersedia.

## 3.2 Kebutuhan Fungsional

**Tabel 3.1. Kebutuhan fungsional sistem dan statusnya.**

| ID | Kebutuhan | Status |
|---|---|---|
| FR-01 | Core menerima plaintext 64-bit dan key 128-bit. | Tersedia di xtea_core. |
| FR-02 | Core menjalankan 32 putaran dan menyediakan output serta done. | Tersedia. |
| FR-03 | Stream menerima delapan byte input. | Tersedia di xtea_stream. |
| FR-04 | Stream memicu core dan menunggu core_done. | Tersedia. |
| FR-05 | Stream mengeluarkan delapan byte dengan valid-ready. | Tersedia. |
| FR-06 | UART RX mengubah frame serial menjadi byte valid. | Rencana; belum ada modul. |
| FR-07 | UART TX mengirim byte ciphertext menjadi frame serial. | Rencana; belum ada modul. |
| FR-08 | Top-level menghubungkan UART RX, stream, dan UART TX. | Rencana; belum ada modul. |

## 3.3 Kebutuhan Nonfungsional
- Portabilitas: core tidak menggunakan primitive khusus vendor.
- Keterulangan: model referensi dan test vector tersedia.
- Keandalan aliran data: output harus ditahan selama out_valid aktif sampai handshake dengan out_ready.
- Timing: target awal pada konfigurasi adalah 20 ns; hasil timing aktual belum diukur.
- Integrasi: setiap interface harus memiliki definisi arah dan lebar sinyal.

## 3.4 Antarmuka xtea_stream yang Tersedia
Lebar total port logika adalah 21 bit: 12 bit input dan 9 bit output. Ini adalah lebar interface RTL, bukan nomor pin board. Rincian port ditunjukkan pada Tabel 3.2.

**Tabel 3.2. Antarmuka modul xtea_stream.**

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| in_valid | Input | 1 | Penanda byte input valid. |
| in_data | Input | 8 | Byte plaintext. |
| out_valid | Output | 1 | Penanda byte output tersedia. |
| out_data | Output | 8 | Byte ciphertext. |
| out_ready | Input | 1 | Penerima siap mengambil byte. |

## 3.5 Antarmuka xtea_core

**Tabel 3.3. Antarmuka modul xtea_core.**

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| start | Input | 1 | Memulai enkripsi. |
| key | Input | 128 | Kunci XTEA. |
| block_in | Input | 64 | Plaintext. |
| block_out | Output | 64 | Ciphertext. |
| busy | Output | 1 | Core sedang bekerja. |
| done | Output | 1 | Enkripsi selesai. |

## 3.6 Antarmuka Eksternal UART yang Direncanakan
Black-box top-level secara konseptual memiliki clk, rst_n, uart_rx (input), dan uart_tx (output). Nomor pin fisik tidak dapat ditentukan sebelum board dan constraint dipilih. Baud rate dan format frame belum diputuskan; 8N1 hanya opsi awal.

## 3.7 Target Clock dan Parameter Awal

Parameter yang sudah terdapat pada konfigurasi dan RTL dirangkum pada Tabel 3.4.

**Tabel 3.4. Parameter awal dari konfigurasi dan RTL.**

| Parameter | Nilai awal | Catatan |
|---|---|---|
| DESIGN_NAME | xtea_stream | Dari config.json. |
| CLOCK_PORT | clk | Dari config.json. |
| CLOCK_PERIOD | 20 ns | Target constraint awal; bukan Fmax terukur. |
| PDK | SKY130 | Target awal; perlu eksplisit di flow final. |
| Lebar port stream | 21 bit | 12 input + 9 output. |
| Putaran XTEA | 32 | Dari RTL. |
| Blok data | 64 bit | 8 byte. |
| Key | 128 bit | Parameter KEY stream. |

## 3.8 Prioritas PPA dan Verifikasi
Prioritas awal: (1) kebenaran fungsional dan stabilitas handshake, (2) pemenuhan timing target, (3) area dan daya. Rencana verifikasi mencakup vector core, pengiriman delapan byte, variasi out_ready, coverage state/transisi, log PASS/FAIL, waveform VCD, lint, pengujian wrapper FPGA, dan analisis LibreLane.

## 3.9 Keputusan Spesifikasi Awal yang Diusulkan
Beberapa parameter belum ditetapkan oleh tim. Agar rancangan Bab IV konsisten, Tabel 3.5 mengusulkan nilai awal. Seluruh nilai dapat diubah tanpa mengubah struktur rancangan karena baud rate ditentukan oleh parameter CLKS_PER_BIT dan clock ditentukan oleh constraint.

**Tabel 3.5. Keputusan spesifikasi awal (usulan, menunggu konfirmasi tim).**

| Parameter | Nilai usulan | Alasan |
|---|---|---|
| Clock sistem | 50 MHz (periode 20 ns) | Sesuai CLOCK_PERIOD pada config.json; umum tersedia pada board FPGA. Board belum dipilih. |
| Baud rate | 115200 | Kecepatan standar yang didukung terminal serial dan konverter USB-UART. |
| Format frame | 8N1 | 1 start bit, 8 data bit (LSB lebih dulu), tanpa parity, 1 stop bit. |
| CLKS_PER_BIT | 434 | 50 MHz / 115200 ≈ 434,03. Galat baud sekitar 0,01%. |
| Urutan byte | Big-endian | Byte pertama adalah byte paling signifikan v0, sama dengan model referensi. |
| Key | Konstan di dalam desain | Pengiriman key melalui UART berada di luar cakupan versi pertama. |
| Pin top-level | 4 sinyal: clk, rst_n, uart_rx, uart_tx | Ditambah VDD dan VSS pada ASIC. Pin yang sedikit memudahkan alur LibreLane. |
| PDK | SKY130A | Target awal; ditetapkan eksplisit pada config.json final. |
| Alur data | Stop-and-wait | Host menunggu 8 byte ciphertext sebelum mengirim blok berikutnya (lihat Bab IV 4.8). |

Estimasi waktu per blok pada nilai usulan dirangkum pada Tabel 3.6. Satu byte UART 8N1 membutuhkan 10 bit sehingga 10 / 115200 ≈ 86,8 µs. Enkripsi memakai sekitar 35 siklus clock (state START pada stream, serta LOAD, 32 putaran ROUND, dan DONE pada core), yaitu sekitar 0,7 µs pada 20 ns per siklus.

**Tabel 3.6. Estimasi waktu proses satu blok pada 50 MHz dan 115200 baud (hasil perhitungan, bukan pengukuran).**

| Tahap | Perhitungan | Waktu |
|---|---|---|
| Menerima 8 byte | 8 × 86,8 µs | ≈ 694 µs |
| Enkripsi XTEA | ≈ 35 siklus × 20 ns | ≈ 0,7 µs |
| Mengirim 8 byte | 8 × 86,8 µs | ≈ 694 µs |
| Total per blok | | ≈ 1,39 ms (≈ 5,8 KB/s) |

Hampir seluruh waktu dipakai oleh UART, sehingga kecepatan UART menjadi faktor pembatas dan bukan kecepatan core enkripsi.

**Risiko timing.** Satu siklus ROUND menghitung dua setengah-ronde berantai (v0_next lalu v1_next). Estimasi Yosys menunjukkan lintasan kombinasional terpanjang sekitar 88 level gerbang. Angka ini bukan timing sebenarnya, tetapi target 20 ns pada Sky130 maupun 50 MHz pada FPGA belum terjamin. Bila slack negatif, mitigasinya adalah memperlonggar periode clock ASIC, menyesuaikan CLKS_PER_BIT dengan clock yang tercapai, atau mengubah core menjadi setengah-ronde per siklus (64 siklus). Keputusan final menunggu hasil run LibreLane dan implementasi FPGA.

---

# BAB IV — PERANCANGAN SISTEM

## 4.1 Arsitektur Sistem Target

**Gambar 4.1. Diagram blok sistem target.** Diagram berikut menunjukkan aliran plaintext dari host, proses byte-stream dan XTEA, lalu pengiriman ciphertext. UART RX/TX ditandai sebagai rancangan karena belum tersedia di repository.

```mermaid
flowchart LR
  PC["Host PC / Terminal Serial"] -->|"Plaintext serial"| RX["UART RX<br/>Wrapper rencana"]
  RX -->|"in_valid + in_data"| STREAM["xtea_stream<br/>Buffer 8 byte + FSM"]
  STREAM -->|"start + block_in"| CORE["xtea_core<br/>XTEA 64-bit / 128-bit"]
  CORE -->|"block_out + done"| STREAM
  STREAM -->|"out_valid + out_data / out_ready"| TX["UART TX<br/>Wrapper rencana"]
  TX -->|"Ciphertext serial"| HOST["Host PC / Terminal"]
  classDef ready fill:#e6f4ef,stroke:#28765b,color:#123b2a;
  classDef plan fill:#fff5df,stroke:#a87922,color:#553b0c;
  class STREAM,CORE ready;
  class RX,TX plan;
```


Alur arsitektur target: Host PC/terminal serial → UART RX → xtea_stream → xtea_core → xtea_stream → UART TX → Host PC/ciphertext. Modul xtea_core dan xtea_stream tersedia; UART RX/TX serta top-level belum ditemukan.

## 4.2 Pembagian Datapath dan Control

**Gambar 4.2. Partisi datapath dan control.** Blok di dalam datapath menangani penyimpanan dan pengolahan data, sedangkan FSM mengatur urutan operasinya.

```mermaid
flowchart TB
  CONTROL["CONTROL PATH / FSM<br/>xtea_stream: RX_BLOCK → START → ENCRYPT → TX_BLOCK<br/>xtea_core: IDLE → LOAD → ROUND → DONE"]
  subgraph DP["DATAPATH"]
    direction LR
    IN["Input byte buffer<br/>shift_reg 64-bit<br/>byte_cnt 3-bit"]
    XTEA["XTEA datapath<br/>v0, v1, sum: 32-bit<br/>round_cnt + key selector"]
    OUT["Output byte buffer<br/>shift_reg 64-bit<br/>out_valid / out_ready"]
    IN --> XTEA --> OUT
  end
  CONTROL -.-> IN
  CONTROL -.-> XTEA
  CONTROL -.-> OUT
```


**Datapath:**
- Buffer masukan shift_reg 64-bit dan penghitung byte byte_cnt 3-bit.
- Register core v0, v1, sum, dan round_cnt.
- Pemilih empat word kunci.
- Buffer keluaran 64-bit dan byte output.

**Control:**
- FSM stream mengatur penerimaan blok, start, menunggu enkripsi, dan transmisi byte.
- FSM core mengatur load, 32 round, dan done.
- Sinyal koordinasi meliputi core_start, core_done, in_valid, out_valid, dan out_ready.

## 4.3 Datapath XTEA Core
Core memecah block_in[63:0] menjadi dua word 32-bit: bagian atas menjadi v0, bagian bawah menjadi v1. Empat word key diambil dari potongan key 32-bit. Pemilih pertama menggunakan dua bit terendah sum; pemilih kedua menggunakan bit [12:11] dari sum_next. Setiap siklus ROUND menghitung v0_next dan v1_next, dan v1_next memakai v0_next. Setelah putaran ke-32, FSM berpindah ke DONE.

## 4.4 Pengelola Byte Stream
Parameter key bawaan adalah 128'h000102030405060708090a0b0c0d0e0f. Pada RX_BLOCK, byte valid digeser ke register 64-bit. Setelah delapan byte terkumpul, FSM masuk START untuk memicu core, lalu ENCRYPT menunggu core_done. Hasil core disimpan ke shift register dan byte_cnt direset. Pada TX_BLOCK, out_valid aktif dan out_data mengambil byte paling signifikan. Setiap handshake out_ready menggeser register; setelah delapan byte, FSM kembali ke RX_BLOCK.

## 4.5 Integrasi UART ke Byte Stream

**Gambar 4.3. Diagram interface eksternal konseptual.** Sinyal uart_rx dan uart_tx berada di wrapper teratas yang direncanakan. Nomor pin fisik dan tipe board belum diputuskan.

```mermaid
flowchart LR
  HOST["Host / USB-UART"] <-->|"UART serial"| WRAP["FPGA top wrapper (rencana)<br/>clk • rst_n • uart_rx • uart_tx"]
  WRAP <-->|"Byte valid-ready"| STREAM["xtea_stream"]
  STREAM <-->|"start / done + blok 64-bit"| CORE["xtea_core"]
  classDef ready fill:#e6f4ef,stroke:#28765b,color:#123b2a;
  classDef plan fill:#fff5df,stroke:#a87922,color:#553b0c;
  class HOST,WRAP plan;
  class STREAM,CORE ready;
```


UART RX yang akan ditambahkan perlu menghasilkan in_valid dan in_data. UART TX perlu mengambil out_data saat out_valid aktif, lalu memberikan out_ready ketika byte dapat diterima. Wrapper harus memastikan byte tidak hilang ketika transmitter sibuk. Baud rate dan format frame harus diputuskan sebelum implementasi.

## 4.6 FSM dan Tabel Transisi

**Gambar 4.4. State diagram xtea_core.** Loop pada ROUND terjadi selama penghitung belum mencapai 31.

```mermaid
stateDiagram-v2
  [*] --> IDLE
  IDLE --> LOAD: start = 1
  LOAD --> ROUND: satu siklus
  ROUND --> ROUND: round_cnt != 31
  ROUND --> DONE: round_cnt == 31
  DONE --> IDLE: siklus berikutnya
```

**Gambar 4.5. State diagram xtea_stream.** RX_BLOCK mengumpulkan delapan byte dan TX_BLOCK mengeluarkan delapan byte menggunakan handshake.

```mermaid
stateDiagram-v2
  [*] --> RX_BLOCK
  RX_BLOCK --> RX_BLOCK: in_valid && byte_cnt != 7
  RX_BLOCK --> START: in_valid && byte_cnt == 7
  START --> ENCRYPT: satu siklus
  ENCRYPT --> ENCRYPT: core_done == 0
  ENCRYPT --> TX_BLOCK: core_done == 1
  TX_BLOCK --> TX_BLOCK: out_ready && byte_cnt != 7
  TX_BLOCK --> RX_BLOCK: out_ready && byte_cnt == 7
```



### FSM xtea_core

**Tabel 4.1. Tabel transisi FSM xtea_core.**

| State | Kondisi | Next state | Aksi |
|---|---|---|---|
| IDLE | start=0 | IDLE | Menunggu permintaan. |
| IDLE | start=1 | LOAD | Terima permintaan enkripsi. |
| LOAD | Selalu | ROUND | Muat v0/v1; reset sum dan round_cnt. |
| ROUND | round_cnt != 31 | ROUND | Update v0, v1, sum, round_cnt. |
| ROUND | round_cnt == 31 | DONE | Selesaikan putaran terakhir. |
| DONE | Selalu | IDLE | Sinyal done aktif selama state DONE. |

### FSM xtea_stream

**Tabel 4.2. Tabel transisi FSM xtea_stream.**

| State | Kondisi | Next state | Aksi |
|---|---|---|---|
| RX_BLOCK | in_valid=1, byte_cnt bukan 7 | RX_BLOCK | Geser byte; increment counter. |
| RX_BLOCK | in_valid=1, byte_cnt=7 | START | Blok 8 byte lengkap. |
| START | Selalu | ENCRYPT | core_start aktif. |
| ENCRYPT | core_done=0 | ENCRYPT | Menunggu core. |
| ENCRYPT | core_done=1 | TX_BLOCK | Simpan output; reset counter. |
| TX_BLOCK | out_ready=1, byte_cnt bukan 7 | TX_BLOCK | Keluarkan byte; shift register. |
| TX_BLOCK | out_ready=1, byte_cnt=7 | RX_BLOCK | Selesaikan pengiriman blok. |

## 4.7 Hierarki Modul

**Gambar 4.6. Hierarki modul.** Modul berlatar hijau sudah ada di repository; modul berlatar kuning masih rencana.

```mermaid
flowchart TB
  TOP["uart_xtea_top (rencana)<br/>clk, rst_n, uart_rx, uart_tx"]
  RX["uart_rx (rencana)"]
  STREAM["xtea_stream"]
  CORE["xtea_core"]
  TX["uart_tx (rencana)"]
  TOP --> RX
  TOP --> STREAM
  TOP --> TX
  STREAM --> CORE
  classDef ready fill:#e6f4ef,stroke:#28765b,color:#123b2a;
  classDef plan fill:#fff5df,stroke:#a87922,color:#553b0c;
  class STREAM,CORE ready;
  class TOP,RX,TX plan;
```

Tabel 4.3 merinci peran dan status tiap modul, sedangkan Tabel 4.4 dan Tabel 4.5 memisahkan antarmuka core dan wrapper FPGA.

**Tabel 4.3 Hierarki modul dan status ketersediaan.**

| Modul | Peran | Status |
|---|---|---|
| xtea_core | Enkripsi blok 64-bit dengan key 128-bit. | Source tersedia. |
| xtea_stream | Mengumpulkan 8 byte, mengontrol core, mengeluarkan 8 byte. | Source tersedia. |
| uart_rx | Serial ke byte dan in_valid. | Belum ditemukan; rencana. |
| uart_tx | Byte ciphertext ke serial. | Belum ditemukan; rencana. |
| uart_xtea_top | Menghubungkan RX, stream, dan TX. | Belum ditemukan; rencana. |


**Tabel 4.4 Antarmuka modul xtea_core.** Port ini merupakan antarmuka internal core enkripsi.

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| start | Input | 1 | Memulai proses enkripsi. |
| key | Input | 128 | Kunci XTEA. |
| block_in | Input | 64 | Plaintext satu blok. |
| block_out | Output | 64 | Ciphertext satu blok. |
| busy | Output | 1 | Menandakan core sedang bekerja. |
| done | Output | 1 | Menandakan proses enkripsi selesai. |

**Tabel 4.5 Antarmuka FPGA top wrapper yang diusulkan (belum diimplementasikan).** Arah sinyal dilihat dari sisi FPGA. Pin fisik board akan ditetapkan setelah board dipilih.

| Port wrapper | Arah | Lebar | Fungsi | Status |
|---|---|---:|---|---|
| clk | Input | 1 | Clock dari board. | Rancangan; sumber clock board TBD. |
| rst_n | Input | 1 | Reset aktif-rendah. | Rancangan. |
| uart_rx | Input | 1 | Jalur serial masuk dari host. | Rancangan; pin fisik TBD. |
| uart_tx | Output | 1 | Jalur serial keluar ke host. | Rancangan; pin fisik TBD. |

Tabel ini adalah spesifikasi awal wrapper, bukan bukti bahwa modul vendor wrapper atau constraint board sudah dibuat.

## 4.8 Perancangan UART RX/TX dan Top-Level (Rencana)
Bagian ini merancang modul yang belum ada di repository. Rancangan mengikuti usulan Tabel 3.5: 8N1, 115200 baud, CLKS_PER_BIT = 434.

**Aliran data dan pengendalian aliran.** uart_rx tidak memiliki mekanisme penahan: setiap byte yang selesai diterima dikeluarkan sebagai pulsa valid satu siklus. xtea_stream hanya menerima byte pada state RX_BLOCK; byte yang tiba pada state START, ENCRYPT, atau TX_BLOCK akan diabaikan. Karena itu protokol yang dirancang adalah stop-and-wait: host mengirim 8 byte, menunggu 8 byte ciphertext, baru mengirim blok berikutnya. Pada arah keluar, uart_tx menyatakan in_ready hanya ketika idle sehingga handshake valid-ready xtea_stream menahan byte berikutnya selama transmisi berlangsung.

**uart_rx.** Sinyal rx diteruskan melalui dua flip-flop sinkronisasi (rx_sync) untuk mencegah metastabilitas. Start bit diperiksa pada tengah periode bit agar kedipan singkat tidak dianggap data; setiap bit data berikutnya diambil pada tengah periodenya, LSB lebih dulu.

**Gambar 4.7. State diagram uart_rx.**

```mermaid
stateDiagram-v2
  [*] --> RX_IDLE
  RX_IDLE --> RX_IDLE: rx_sync = 1
  RX_IDLE --> RX_START: rx_sync = 0
  RX_START --> RX_DATA: tengah bit start, rx_sync = 0
  RX_START --> RX_IDLE: tengah bit start, rx_sync = 1 (glitch)
  RX_DATA --> RX_DATA: bit_idx != 7
  RX_DATA --> RX_STOP: bit_idx == 7
  RX_STOP --> RX_IDLE: akhir bit stop, valid = 1 satu siklus
```

**Tabel 4.6. Antarmuka modul uart_rx (rencana).**

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| rx | Input | 1 | Jalur serial dari host. |
| out_valid | Output | 1 | Satu siklus ketika byte lengkap diterima. |
| out_data | Output | 8 | Byte yang diterima. |

Parameter: CLKS_PER_BIT (bawaan 434).

**uart_tx.** Byte disimpan ketika in_valid dan in_ready bernilai 1 pada tepi clock yang sama, kemudian dikirim sebagai start bit, delapan data bit (LSB lebih dulu), dan stop bit, masing-masing selama CLKS_PER_BIT siklus.

**Gambar 4.8. State diagram uart_tx.**

```mermaid
stateDiagram-v2
  [*] --> TX_IDLE
  TX_IDLE --> TX_IDLE: in_valid = 0
  TX_IDLE --> TX_START: in_valid = 1 (byte disimpan)
  TX_START --> TX_DATA: satu periode bit
  TX_DATA --> TX_DATA: bit_idx != 7
  TX_DATA --> TX_STOP: bit_idx == 7
  TX_STOP --> TX_IDLE: satu periode bit
```

**Tabel 4.7. Antarmuka modul uart_tx (rencana).**

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| in_valid | Input | 1 | Byte pada in_data valid (dari out_valid xtea_stream). |
| in_data | Input | 8 | Byte yang akan dikirim (dari out_data xtea_stream). |
| in_ready | Output | 1 | 1 pada TX_IDLE (menuju out_ready xtea_stream). |
| tx | Output | 1 | Jalur serial ke host; bernilai 1 saat idle. |

**uart_xtea_top.** Modul ini hanya menghubungkan uart_rx, xtea_stream, dan uart_tx tanpa logika tambahan: out_valid dan out_data uart_rx menuju in_valid dan in_data xtea_stream, sedangkan out_valid, out_data, dan out_ready xtea_stream terhubung ke in_valid, in_data, dan in_ready uart_tx.

**Tabel 4.8. Antarmuka modul uart_xtea_top (rencana).**

| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| clk | Input | 1 | Clock sistem. |
| rst_n | Input | 1 | Reset aktif-rendah. |
| uart_rx | Input | 1 | Serial masuk dari host. |
| uart_tx | Output | 1 | Serial keluar ke host. |

Modul-modul ini ditulis dengan gaya yang sama dengan xtea_core (always_ff, always_comb, enum) agar lolos lint dan tidak membentuk latch.

## 4.9 Golden Model dan Testbench

Model referensi berada pada tb/xtea_golden.py dengan fungsi enkripsi/dekripsi, self-test round-trip, dan generator vector. Model ini diverifikasi silang dengan 10 vektor uji dari paket crypto/xtea bahasa Go (tb/vectors_go.txt), sehingga kebenarannya tidak hanya bergantung pada implementasi buatan sendiri. Skrip tb/run_tests.sh menjalankan lint dan seluruh simulasi, lalu menyimpan log serta waveform. Hasilnya dirangkum pada Tabel 4.9.

**Tabel 4.9. Ringkasan hasil verifikasi (dijalankan 10 Desember 2026).**

| Pengujian | Berkas | Hasil | Bukti |
|---|---|---|---|
| xtea_core terhadap golden model, 105 vektor | tb/xtea_core_quick_tb.sv, tb/vectors.txt | PASS | tb/logs/xtea_core_sim.log, tb/waveforms/xtea_core.vcd |
| xtea_stream, 53 vektor kunci tetap, out_ready acak | tb/xtea_stream_tb.sv, tb/vectors_fixedkey.txt | PASS | tb/logs/xtea_stream_sim.log, tb/waveforms/xtea_stream.vcd |
| xtea_core terhadap 10 vektor referensi independen (Go crypto/xtea) | tb/vectors_go.txt | PASS | tb/logs/xtea_core_go_vectors.log |
| xtea_core: 115 vektor, skenario terarah, dan coverage FSM | tb/xtea_core_tb.sv | PASS | tb/logs/xtea_core_full_sim.log, tb/waveforms/xtea_core_full.vcd |
| Lint Verilator -Wall (xtea_core dan xtea_stream) | src/*.sv | Bersih | tb/logs/lint.log |

Testbench lengkap xtea_core (tb/xtea_core_tb.sv) menguji skenario terarah: start saat ROUND dan saat DONE diabaikan, reset asinkron di tengah enkripsi, dua enkripsi berurutan dengan kunci berbeda, sinyal done tepat satu siklus, busy dan done tidak pernah bersamaan, serta latensi tetap 34 siklus dari start sampai done. Coverage FSM diukur oleh monitor di dalam testbench: keempat state (IDLE, LOAD, ROUND, DONE) dan keenam transisi legal terlewati, dan tidak ada transisi ilegal saat rst_n = 1. Untuk memastikan testbench benar-benar mendeteksi kesalahan, empat mutasi RTL (DELTA salah, jumlah putaran 31, IDLE langsung ke ROUND, DONE menerima start) semuanya menghasilkan FAIL. Variasi out_ready acak pada testbench xtea_stream menguji penahan pada TX_BLOCK. Testbench untuk uart_rx, uart_tx, dan uart_xtea_top menunggu modulnya dibuat.

Gambar 4.9 memperlihatkan bentuk gelombang satu proses enkripsi pada xtea_core yang direkam dari tb/waveforms/xtea_core_full.vcd. Sinyal start naik satu siklus, lalu state berpindah dari IDLE (0) ke LOAD (1) selama satu siklus, ke ROUND (2) selama 32 siklus, ke DONE (3) selama satu siklus, dan kembali ke IDLE (0). Selama ROUND, sum bertambah DELTA tiap siklus (0000..., 9E37..., 3C6E..., dan seterusnya) sedangkan v0 dan v1 berubah hingga akhirnya block_out bernilai 497DF3D072612CB5, sama dengan ciphertext dari golden model untuk plaintext 4142434445464748 dan kunci 000102030405060708090a0b0c0d0e0f. Nilai block_out sebelum enkripsi dimulai (EE7A716F...) adalah sisa hasil enkripsi sebelumnya, bukan bagian dari enkripsi ini.

**Gambar 4.9. Bentuk gelombang satu proses enkripsi XTEA pada xtea_core (GTKWave).**

![](figures/10-gelombang-xtea-core.png)


## 4.10 Pekerjaan Lanjutan
1. Implementasikan uart_rx, uart_tx, dan uart_xtea_top sesuai Bagian 4.8, lengkap dengan testbench self-checking.
2. Konfirmasi keputusan Tabel 3.5 dengan tim: board FPGA, clock, baud rate, dan format frame.
3. Buat wrapper FPGA, file pin dan timing constraint, jalankan implementasi, dan catat resource serta Fmax.
4. Ubah DESIGN_NAME pada librelane/config.json ke top-level final (uart_xtea_top), jalankan flow, dan simpan folder run terbaru.
5. Analisis log LibreLane (statistik sel, slack, daya, ukuran die/core, DRC, LVS) dan susun tabel FPGA vs ASIC.
6. Tambahkan coverage FSM untuk xtea_stream, uart_rx, dan uart_tx setelah modul UART dibuat.
7. Ikuti panduan docs/librelane-run.md untuk run LibreLane dan pengumpulan data analisis.

## Referensi
- ACK3DAB3. (2026). *Final Project: Aplikasi Sistem Digital* [Panduan tugas besar].
- IEEE. (2023). *IEEE Standard for SystemVerilog—Unified Hardware Design, Specification, and Verification Language (IEEE Std 1800-2023).* https://standards.ieee.org/ieee/1800/7743/
- LibreLane. (n.d.). *Built-in flows and their configuration variables.* https://librelane.readthedocs.io/en/stable/reference/flows.html
- Microchip Technology Inc. (2003). *AN774: Asynchronous Communications with the PICmicro USART.* https://www.microchip.com/content/dam/mchp/documents/OTH/ApplicationNotes/ApplicationNotes/00774a.pdf
- Needham, R. M., & Wheeler, D. J. (1997). *Tea extensions.*
- SkyWater PDK. (n.d.). *SKY130 PDK documentation.* https://skywater-pdk.readthedocs.io/en/main/
- The Go Authors. (n.d.). *Package xtea: test vectors (xtea_test.go).* https://go.googlesource.com/crypto/+/refs/tags/v0.2.0/xtea/xtea_test.go
- Inxindo1. (2026). *tubesApsisdik-xtea-uart* [Repository GitHub]. https://github.com/Inxindo1/tubesApsisdik-xtea-uart

## Inventaris Repository
Snapshot branch main setelah pembaruan 10 Desember 2026:
- Ada: src/xtea_core.sv, src/xtea_stream.sv, tb/xtea_golden.py, tb/xtea_core_quick_tb.sv, tb/xtea_core_tb.sv, tb/xtea_stream_tb.sv, tb/run_tests.sh, docs/librelane-run.md, tiga file vector (vectors.txt, vectors_fixedkey.txt, vectors_go.txt), log di tb/logs, waveform di tb/waveforms, sumber dan gambar diagram di docs/figures, dan librelane/config.json.
- Belum ada: uart_rx, uart_tx, uart_xtea_top, isi folder fpga/, hasil run LibreLane.
- librelane/config.json menetapkan DESIGN_NAME=xtea_stream, CLOCK_PORT=clk, CLOCK_PERIOD=20; konfigurasi PDK dan hasil run belum tersedia.
