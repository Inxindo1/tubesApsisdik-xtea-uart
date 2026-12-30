# Panduan Run LibreLane dan Analisis Log (Peran A)

Dokumen ini dipakai untuk menjalankan alur RTL-to-GDSII pada `xtea_stream` (21 pin) dan mengumpulkan data untuk Bab V (analisis log) dan tabel FPGA vs ASIC. Run dilakukan di laptop (WSL2 Ubuntu + Nix), bukan di sandbox.

## 1. Sebelum run
```bash
cd ~/tubesApsisdik-xtea-uart
git pull
bash tb/run_tests.sh            # harus: LINT_OK x2, PASS x4
cat librelane/config.json       # DESIGN_NAME=xtea_stream, VERILOG_FILES=dir::../src/*.sv
```

## 2. Jalankan flow
```bash
cd ~/librelane
nix-shell                       # prompt berubah menjadi [nix-shell:...]
cd ~/tubesApsisdik-xtea-uart/librelane
librelane --run-tag run20ns config.json
```
Hasil ada di `librelane/runs/run20ns/`. Folder `runs/` harus ikut di-commit (aturan repo), jadi jangan di-ignore.

## 3. Risiko timing pada 20 ns
Yosys memperkirakan lintasan kombinasional terpanjang `xtea_core` sekitar 88 level gerbang, karena satu siklus menghitung dua setengah-ronde berantai (v0_next lalu v1_next) dengan beberapa penjumlah 32-bit. Ini estimasi topologis, bukan timing sebenarnya, tetapi 20 ns (50 MHz) mungkin tidak tercapai pada Sky130. Jika `timing__setup__ws` negatif (atau log menyebut setup violation), ulangi dengan periode lebih longgar dari salinan config:
```bash
sed 's/"CLOCK_PERIOD": 20/"CLOCK_PERIOD": 30/' config.json > config_30ns.json
librelane --run-tag run30ns config_30ns.json
```
Jika 30 ns masih gagal, coba 40 ns. Catat periode terkecil yang lolos sebagai hasil timing ASIC. Jika clock sistem akhirnya bukan 50 MHz, sesuaikan `CLKS_PER_BIT` (clock / 115200) di laporan Tabel 3.5. Opsi lain bila perlu frekuensi tinggi: ubah core menjadi setengah-ronde per siklus (64 siklus, lintasan sekitar setengahnya); ini keputusan tim.

## 4. Data yang harus dikumpulkan
Jalankan dari folder `librelane/` (ganti nama run):
```bash
RUN=runs/run20ns
ls $RUN                                   # daftar langkah (yosys, openroad, magic, klayout, netgen, ...)
ls $RUN/final                             # gds, lef, def, nl, sdc, spef, metrics.json ...
python3 - <<PY
import json,re
m=json.load(open("$RUN/final/metrics.json"))
pat=re.compile(r"(instance__count|instance__area|die__area|core__area|utilization|ws|tns|drc|lvs|power__total|wire__length|antenna)")
for k in sorted(m):
    if pat.search(k): print(f"{k:60s} {m[k]}")
PY
```
Nama kunci metrik dapat berbeda antar versi; skrip di atas menyaring dengan pola, jadi cukup salin seluruh keluarannya.

| Kebutuhan laporan | Sumber |
|---|---|
| Statistik sel dan area sintesis | folder langkah Yosys (`*yosys-synthesis/reports/stat.rpt`) |
| Setup/hold slack, clock yang tercapai | folder `*openroad-stapostpnr` (laporan timing) |
| Ukuran die dan core, utilisasi | `final/metrics.json` |
| Daya total | `final/metrics.json` atau laporan STA |
| DRC (Magic dan KLayout) | folder `*magic-drc` dan `*klayout-drc`, harus 0 error |
| LVS | folder `*netgen-lvs` dan `*checker-lvs`, harus clean |
| Layout | `final/gds/xtea_stream.gds`, buka dengan KLayout; ambil screenshot |

## 5. Yang disimpan ke repo
1. Folder `librelane/runs/<run terbaik>/` (termasuk `final/`).
2. Screenshot layout KLayout di `docs/figures/`.
3. Catatan hasil ke `docs/analisis-librelane.md` (tabel metrik, penjelasan slack, area, daya, DRC, LVS).

## 6. Kriteria selesai peran A
- [ ] Testbench PASS, lint bersih, log dan VCD tersimpan (sudah)
- [ ] `librelane` selesai tanpa error pada `xtea_stream` atau top-level final
- [ ] DRC 0 dan LVS clean
- [ ] Setup dan hold slack tidak negatif pada periode yang dilaporkan
- [ ] Metrik dan screenshot layout tersimpan di repo
- [ ] Analisis log tertulis dan data masuk tabel FPGA vs ASIC

## Run untuk top-level `uart_xtea_top` (setelah UART dari anggota B masuk ke `main`)

Jalankan setelah `src/uart_rx.sv`, `src/uart_tx.sv`, dan `src/uart_xtea_top.sv` ada di repo dan semua tes PASS.

**1. Ambil kode terbaru dan uji** (Ubuntu, di luar nix-shell):

```bash
cd ~/tubesApsisdik-xtea-uart
git pull
bash tb/run_tests.sh
```

**2. Buat config ASIC.** Clock ASIC 33,3 MHz, sehingga `CLKS_PER_BIT` = 289 (bawaan RTL 434 untuk FPGA 50 MHz). Nilainya diatur lewat `SYNTH_PARAMETERS`:

```bash
cd ~/tubesApsisdik-xtea-uart/librelane
cat > config_top_30ns.json <<'JSON'
{
  "DESIGN_NAME": "uart_xtea_top",
  "VERILOG_FILES": "dir::../src/*.sv",
  "CLOCK_PORT": "clk",
  "CLOCK_PERIOD": 30,
  "SYNTH_PARAMETERS": ["CLKS_PER_BIT=289"]
}
JSON
```

Jika LibreLane menolak `SYNTH_PARAMETERS`, hapus baris itu dan ubah nilai bawaan `CLKS_PER_BIT` di `uart_xtea_top.sv` sementara untuk run ini (jangan di-commit), atau minta Claude menyiapkan versi lain.

**3. Jalankan LibreLane** (masuk nix-shell):

```bash
cd ~/librelane
nix-shell
```

Di dalam `nix-shell`:

```bash
cd ~/tubesApsisdik-xtea-uart/librelane
librelane --run-tag runtop30ns config_top_30ns.json
```

**4. Ambil angka** setelah muncul `Flow complete`:

```bash
python3 - <<'EOF'
import json,re
m=json.load(open("runs/runtop30ns/final/metrics.json"))
pat=re.compile(r"(^timing__setup__ws$|setup_vio__count$|^timing__hold__ws$|design__instance__count$|design__instance__area$|power__total|magic__drc_error|design__lvs_error|design__die__area|route__antenna_violation__count|route__wirelength$)")
for k,v in m.items():
    if pat.search(k): print(k,v)
EOF
```

**5. Simpan ke repo.** Ketik `exit` satu kali untuk keluar dari nix-shell, lalu:

```bash
cd ~/tubesApsisdik-xtea-uart
git add librelane/config_top_30ns.json librelane/runs/runtop30ns
git commit -m "chore: hasil LibreLane uart_xtea_top 30 ns"
git push
```

Kirim output angka ke Claude untuk memperbarui `docs/analisis-librelane.md` dan Bab V. Jika ada setup violation, ulangi dengan `CLOCK_PERIOD` 40 dan `--run-tag runtop40ns`.
