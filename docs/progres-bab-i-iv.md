# Laporan Progres Tugas Besar — XTEA UART (BAB I–IV)

> Dokumen progres awal berdasarkan repository branch main yang diperiksa pada 9 Desember 2026. Bagian yang belum tersedia diberi status rencana/belum tersedia dan tidak diklaim selesai.

## Identitas Proyek
- Mata kuliah: ACK3DAB3 — Aplikasi Sistem Digital
- Tema: 01 — Secure Communication
- Judul kerja: Perancangan Digital Core Enkripsi XTEA melalui UART Berbasis Finite State Machine (FSM)
- Algoritma: XTEA, blok 64-bit, kunci 128-bit, 32 putaran
- Target PDK: SKY130 (rencana; perlu dikonfirmasi pada konfigurasi LibreLane final)
- Repository: https://github.com/Inxindo1/tubesApsisdik-xtea-uart

## Catatan Status
Repository sudah memuat src/xtea_core.sv, src/xtea_stream.sv, model referensi Python, testbench, vector, dan konfigurasi LibreLane awal. Namun, UART RX/TX, top-level integrasi UART, wrapper FPGA, pin constraint, hasil simulasi tersimpan, dan hasil run LibreLane desain ini belum ditemukan. Diagram sistem akhir di bawah adalah arsitektur target.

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
1. Menghasilkan rancangan digital core XTEA dengan antarmuka blok 64-bit dan key 128-bit.
2. Menyusun FSM untuk pengumpulan data, pemicu enkripsi, pemantauan selesai, dan pengiriman hasil.
3. Menentukan pembagian datapath-control dan spesifikasi antarmuka antar-modul.
4. Menggunakan model referensi Python dan testbench untuk membandingkan hasil RTL dengan ciphertext yang diharapkan.
5. Menyiapkan dasar rancangan portable untuk wrapper FPGA dan implementasi ASIC berbasis PDK terbuka.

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

## 2.8 PDK SKY130
PDK menyediakan model teknologi, aturan desain, dan pustaka sel standar untuk implementasi fisik. SKY130 merupakan salah satu PDK terbuka yang dapat digunakan pada alur desain digital. Penggunaan SKY130 pada proyek ini merupakan target awal dan perlu dikonfirmasi dalam konfigurasi flow final.

## 2.9 RTL-to-GDSII dengan LibreLane
Alur RTL-to-GDSII mencakup pemeriksaan RTL, sintesis, floorplanning, placement, clock-tree synthesis, routing, pemeriksaan timing, dan pemeriksaan fisik. Metrik yang perlu dianalisis meliputi statistik sel, area, setup/hold slack, jalur kritis, daya, ukuran die/core, DRC, dan LVS. Hasil run untuk desain ini belum tersedia dalam repository.

## 2.10 Golden Model dan Verifikasi
File tb/xtea_golden.py menyediakan model referensi enkripsi/dekripsi, self-test round-trip, dan generator vector. Testbench xtea_core_quick_tb.sv dan xtea_stream_tb.sv membandingkan keluaran RTL dengan ciphertext referensi. Keberadaan testbench belum membuktikan test telah lulus; log PASS/FAIL dan VCD harus disimpan setelah simulasi dijalankan.

---

# BAB III — SPESIFIKASI SISTEM

## 3.1 Deskripsi Umum
Sistem target menerima plaintext dari komputer melalui UART, mengumpulkan delapan byte menjadi blok 64-bit, menjalankan enkripsi XTEA, lalu mengirim ciphertext kembali melalui UART. Core pemrosesan dibuat portable; UART RX/TX ditempatkan pada wrapper komunikasi. Saat ini repository baru berisi xtea_core dan xtea_stream; interface UART belum tersedia.

## 3.2 Kebutuhan Fungsional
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
Lebar total port logika adalah 21 bit: 12 bit input dan 9 bit output. Ini adalah lebar interface RTL, bukan nomor pin board.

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
| State | Kondisi | Next state | Aksi |
|---|---|---|---|
| IDLE | start=0 | IDLE | Menunggu permintaan. |
| IDLE | start=1 | LOAD | Terima permintaan enkripsi. |
| LOAD | Selalu | ROUND | Muat v0/v1; reset sum dan round_cnt. |
| ROUND | round_cnt != 31 | ROUND | Update v0, v1, sum, round_cnt. |
| ROUND | round_cnt == 31 | DONE | Selesaikan putaran terakhir. |
| DONE | Selalu | IDLE | Sinyal done aktif selama state DONE. |

### FSM xtea_stream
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

## 4.8 Golden Model dan Testbench

Catatan: source golden model dan testbench sudah ada, tetapi log PASS/FAIL hasil eksekusi dan waveform VCD belum disimpan sebagai bukti pada repository. Status verifikasi belum boleh dinyatakan lulus sebelum eksekusi dan pencatatan hasil dilakukan.


Model referensi berada pada tb/xtea_golden.py dengan fungsi enkripsi/dekripsi, self-test round-trip, dan generator vector. Testbench core adalah tb/xtea_core_quick_tb.sv; testbench stream adalah tb/xtea_stream_tb.sv. File vector yang tersedia adalah tb/vectors.txt dan tb/vectors_fixedkey.txt. Log PASS/FAIL dan waveform VCD perlu disimpan setelah eksekusi; keberadaan source testbench saja belum membuktikan seluruh pengujian lulus.

## 4.9 Pekerjaan Lanjutan
1. Jalankan testbench dan simpan log serta VCD.
2. Implementasikan UART RX dan UART TX.
3. Buat top-level integrasi UART.
4. Tentukan board, baud rate, format frame, dan file pin/timing constraint.
5. Jalankan lint RTL.
6. Lengkapi konfigurasi LibreLane untuk PDK yang dipilih, jalankan flow, dan simpan log analisis.
7. Tambahkan wrapper FPGA, demo, laporan resource/Fmax, GDS, DRC, dan LVS.

## Referensi
- ACK3DAB3. (2026). *Final Project: Aplikasi Sistem Digital* [Panduan tugas besar].
- IEEE. (2023). *IEEE Standard for SystemVerilog—Unified Hardware Design, Specification, and Verification Language (IEEE Std 1800-2023).* https://standards.ieee.org/ieee/1800/7743/
- LibreLane. (n.d.). *Built-in flows and their configuration variables.* https://librelane.readthedocs.io/en/stable/reference/flows.html
- Microchip Technology Inc. (2003). *AN774: Asynchronous Communications with the PICmicro USART.* https://www.microchip.com/content/dam/mchp/documents/OTH/ApplicationNotes/ApplicationNotes/00774a.pdf
- Needham, R. M., & Wheeler, D. J. (1997). *Tea extensions.*
- SkyWater PDK. (n.d.). *SKY130 PDK documentation.* https://skywater-pdk.readthedocs.io/en/main/
- Inixindo1. (2026). *tubesApsisdik-xtea-uart* [Repository GitHub]. https://github.com/Inxindo1/tubesApsisdik-xtea-uart

## Inventaris Repository
Snapshot branch main saat diperiksa:
- Ada: src/xtea_core.sv, src/xtea_stream.sv, tb/xtea_golden.py, tb/xtea_core_quick_tb.sv, tb/xtea_stream_tb.sv, dua file vector, dan librelane/config.json.
- Folder fpga/ dan docs/ sebelumnya hanya berisi .gitkeep.
- librelane/config.json menetapkan DESIGN_NAME=xtea_stream, CLOCK_PORT=clk, CLOCK_PERIOD=20; konfigurasi PDK dan hasil run belum tersedia.
