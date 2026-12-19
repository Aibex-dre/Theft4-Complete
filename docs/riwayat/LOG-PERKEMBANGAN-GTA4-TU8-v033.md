# LOG PERKEMBANGAN PROYEK GTA IV TU8 --- NINTENDO SWITCH

**Versi:** 033\
**Tanggal pembaruan:** 13 Desember 2026 (sekitar pukul 18.35 WITA)\
**Proyek:** BigTheftNX-4 Beta 2 / GTA IV TU8 (0.0.8.6, PAL)\
**Status:** LOADING LOOP TERPECAHKAN --- game masuk "Starting a new game" dan cutscene awal Niko di kapal.
**Crash saat gameplay pertama** karena fungsi yang terlewat codegen; perbaikan batch (32 fungsi) sudah disiapkan,
**belum dipasang, belum codegen, belum build**.

> Log ini adalah **tambahan** untuk v030, v031, dan v032, bukan pengganti.
> Jangan menghapus log lama, backup, manifest, atau `logs-lama-*`.
> Semua file turunan game bersifat PRIBADI, jangan dibagikan.

------------------------------------------------------------------------

## 1. Ringkasan satu paragraf

Sesudah v032, patch `OnConfigurePaths` dipasang dan drive `update:` berhasil terpasang.
Loading tetap berputar. Uji tanpa save membuktikan save **bukan** penyebab. Lewat
diagnostik bawaan port (profiler CPU dan *quiet stall dump*), thread utama terbukti
terkunci di `sub_821B5538`, yaitu **pemeriksaan keaslian data yang ditambahkan TU8**.
Pemeriksaan ini menghitung hash 21 file data, dan bila tidak cocok, sengaja masuk
perulangan tanpa akhir (`b .`). Enam file disc tidak cocok dengan tabel TU8. Pemeriksaan
itu dilewati lewat hook di `main.cpp`. Hasilnya loading tembus dan cutscene awal berjalan.
Saat masuk gameplay, game crash: `Call to invalid or unregistered function at guest
address 0x8259C1E0`. Pemindaian seluruh kode TU8 menemukan 32 fungsi yang dipakai game
tetapi tidak dibuat oleh codegen. Daftar perbaikannya sudah disiapkan (`PATCH-GAPS-TU8-32.zip`).

------------------------------------------------------------------------

## 2. Kronologi sesi ini

### 2.1 Patch `update:` (dari v032) dipasang dan dibuild

- `PASANG-PATCH-UPDATE.ps1`: PASS. Backup `C:\BTNX-BACKUP\renut_app.h.sebelum-update-20261213-092602`.
  SHA-256 `renut_app.h` sebelum `E286A2CD...B435`, sesudah `CE30055D...AC19`.
- Build LTO: `renut.nro` 75.812.575 byte, 13/12/2026 16:53, `fd8e338c23db-dirty`.
- NRO lama dicadangkan: `C:\BTNX-BACKUP\renut-v028-sebelum-patch-update.nro` dan
  `C:\BTNX-BACKUP\sd-theft4-ultimate-v028.nro`.
- Folder `G:\switch\theft4-ultimate\update\` (15 file dari `UPDATE-TU8-PRIBADI.zip`,
  **tanpa `default.xexp`**), `attrib -a` sudah dijalankan.
- Hasil: log `mounted '/switch/theft4-ultimate/update' ... 21 entries` --- **TERBUKTI berhasil**.
  Error `entityFx.dat`, `AMERICAN.GXT`, `update.img`, `FRONTEND_360.DAT`, `shaders\dcl\*` hilang.

### 2.2 Error yang tersisa dan terbukti bukan penyebab

Dibandingkan dengan log versi disc yang jalan normal (11 Desember):
- `game:\xbox360\audio\config\*` (10 file) dan `cache:\valid.txt` / `cache1:\valid.txt`
  muncul **persis sama** di versi disc, jadi bukan penyebab.
- `update:\shaders\rage_postfx_e2dcl\rage_postfx_e2dcl\rage_postfx_e2.dcl` dan
  `water_e2dcl\...`: jalur ganda yang baru muncul. Belum terbukti berbahaya, catatan terbuka.

### 2.3 Uji tanpa save --- hipotesis save GUGUR

- Save dicadangkan: `C:\BTNX-BACKUP\save-00000001\` (`SGTA400`, `SGTA412`).
- Folder save di SD diganti nama: `...\545407F2\00000001.cadangan` (**masih tersembunyi saat ini**).
- New Game: tetap macet di video intro yang berulang.
- `rex_profile.log`: **Main XThread CPU 100%**, pembacaan file berhenti total.

### 2.4 Diagnostik: profiler CPU + quiet stall dump

`gta4.toml` diagnostik dipasang (backup asli: `C:\BTNX-BACKUP\gta4-sebelum-diagnostik.toml`).
Perubahan hanya:
- `switch_profile_stacks = true` (asli `false`)
- `banjo_cpu_profiler = true` (baris baru)
- `banjo_stall_watch_quiet_seconds = 20` (baris baru)

Penamaan alamat dijalankan di PC:
```
set DEVKITPRO=C:\devkitPro
"C:\Program Files\Python313\python.exe" C:\BTNX\ultimate\tools\switch-cpu-profile.py <banjo_profiler.log> --elf C:\BTNX\ultimate\app\out\switch-lto\renut --top 40 > C:\BTNX-BACKUP\profil-tu8.txt
```
Catatan: file ELF bernama `renut` (tanpa akhiran). Variabel `DEVKITPRO` bawaan Windows
berisi `/opt/devkitpro`, sehingga harus di-`set` dulu di jendela cmd.

Hasil: Main XThread 77,8% di `__imp__sub_821B5538`. Empat dump berturut-turut, pc selalu
di fungsi itu, sekitar 24 detik CPU di antara dua dump.

### 2.5 Penyebab loading loop --- TERBUKTI: pemeriksaan data TU8

Hasil analisis kode TU8 (`new_image.bin`):
- `sub_821B5600` = pembungkus fopen milik game. Setelah membuka file mode baca, TU8 memanggil `sub_821B5538`.
- `sub_821B5538`:
  1. Hash nama file (joaat, termasuk `/`) dicari di tabel 21 nama (`0x82A917B8`).
  2. Bila ada, isi file di-hash oleh `sub_821B5450`: SHA-1 atas data ditambah 4 byte
     ukuran file (big-endian), lalu kelima word di-XOR.
  3. Hasilnya dibandingkan dengan tabel (`0x82A91810`, 3 varian × 21 × 2 nilai).
  4. Bila tidak cocok: `b .` di `0x821B55F8` (perulangan tanpa akhir yang disengaja).
- Kode ini **tidak ada di versi disc**. Pembungkus fopen disc (`0x82192840`) langsung membuka file.
- Rumus hash diverifikasi: 10 file disc cocok persis dengan tabel TU8.
- **Enam file disc tidak cocok:** `handling.dat`, `popcycle.dat`, `explosionfx.dat`,
  `action_table.csv`, `pedpersonality.dat`, `scenarios.ipl`.
- Versi yang diharapkan TU8 **tidak ada** di paket TU8. `update.img` sudah dibongkar:
  isinya hanya 19 script `.sco` multiplayer. Asal versi yang cocok belum diketahui.

### 2.6 Perbaikan 1: hook `sub_821B5538` (TERPASANG, TERUJI)

- `PATCH-TU8-CEK-DATA.zip` → `PASANG-PATCH-TU8-CEK.ps1`: PASS.
- Backup: `C:\BTNX-BACKUP\main.cpp.sebelum-tu8cek-20261213-173233`.
  SHA-256 `main.cpp` sebelum `E298CEB4...F099B`, sesudah `17417EAD...7DEBDA`.
- Isi: `REX_HOOK_RAW(sub_821B5538)` di akhir `ultimate\app\src\main.cpp`. Pemeriksaan
  dilewati, dan maksimal 32 nama file dicatat sebagai `[tu8] data check skipped`.
- Setelah itu: `C:\BTNX\ultimate> python tools\direct_calls.py --redo`
  → `106723 calls in 1 files; 1294 hooked addresses respected`.
  Cek: `renut_recomp.14.cpp:2791: sub_821B5538(ctx, base);` (tanpa `__imp__`), artinya benar.
- **Script build yang benar:** `cd /d C:\BTNX` lalu `tools\ultimate\build_switch.bat lto`.
  (`ultimate\tools\build_switch.bat` SALAH untuk proyek ini: CMake error jalur `/c/BTNX/...C:/...`.)
- Build: `C:\BTNX\ultimate\app\out\switch-lto\renut.nro` (lto, `fd8e338c23db-dirty`).
  NRO SD sebelumnya dicadangkan: `C:\BTNX-BACKUP\sd-theft4-ultimate-sebelum-tu8cek.nro`.

**Hasil uji di Switch:**
- Loading tembus, muncul "Starting a new game", lalu cutscene awal Niko di kapal berjalan.
- File yang tercatat dilewati pemeriksaannya, antara lain: `common:/DATA/FONTS.DAT`,
  `LOADINGSCREENS_360.DAT`, `version.txt`, `VISUALSETTINGS.DAT`, `platform:/stream.ini`,
  `taskParams.txt`, `*.ped`, `Combat\*.cmb`.
- Efek samping: game memakai versi disc dari 6 file tadi. Kemungkinan aman, belum terbukti.

### 2.7 Crash saat masuk gameplay --- TERBUKTI: fungsi tidak dibuat codegen

```
[bad call] target 8259C1E0 lr 82844BA0 ...
[FATAL] Call to invalid or unregistered function at guest address 0x8259C1E0
```
`rex_crash.log`, guest backtrace: `82844BA0, 825E8864, 82845538, 82143238, 82140108, 821B35B4, 8284755C, 82A11428`.

- `0x8259C1E0` adalah handler native script (fungsi daun, tanpa prolog). Letaknya tepat
  setelah `b 0x82596298`, yaitu akhir `sub_8259C1C0`.
- Padanan disc: `0x82561510` (gap 88 byte). Di `gta4_eu_base_gaps_bulk.toml` entri ini
  **dinonaktifkan sebagai "belum pasti"**.
- Masih ada 357 gap nonaktif (147 terbukti cocok pola, 23 tidak cocok, 187 tanpa pasangan alamat).

### 2.8 Pemindaian fungsi yang terlewat (daftar fungsi TU8 dari PC)

Daftar diambil dengan:
`findstr /c:"{ 0x8" C:\BTNX\ultimate\app\generated\*_init.cpp > C:\BTNX-BACKUP\daftar-fungsi-tu8.txt`
(38.918 fungsi). Lalu dipindai semua pasangan `lis/addi` dan word data berisi alamat kode
yang tidak ada di daftar itu: 1.247 kandidat. Yang dibuang:
- 1.201 tabel lompatan (tepat setelah `bctr`);
- 6 label yang dilompati dari dalam fungsinya sendiri;
- 8 handler pengecualian (dirujuk dari tabel scope di sekitar `0x82106xxx`, membaca `r31`);
  yaitu `827AD180`, `82923330`, `82A00AEC`, `82A04D00`, `82A08EE8`, `82A16C68`, `82A183D0`, `82A18548`.

**Tersisa 32, lolos semua cek (termasuk baca-register-sebelum-tulis):**
- 20 handler native script (alamat diserahkan ke pendaftaran native lewat `r4`), di rentang
  `0x82581528`--`0x825E5C90`, termasuk `0x8259C1E0`.
- 12 thunk vtable penggeser `this` (`addi r3,r3,-4/-16; b ...`), di `0x82194838`--`0x821A2EB8`,
  dirujuk dari vtable di `0x820BE6xx`.

### 2.9 Perbaikan 2 yang disiapkan (BELUM DIPASANG)

`PATCH-GAPS-TU8-32.zip`:
- `PASANG-GAPS-TU8.ps1`: mencadangkan
  `C:\BTNX-BACKUP\gta4_eu_base_gaps_bulk.toml.sebelum-gaps32-<stamp>`, menolak entri ganda,
  menambahkan 32 entri ke `C:\BTNX\ultimate\app\config\gta4_eu_base_gaps_bulk.toml`, lalu
  memvalidasi dengan `tomllib`. Bila gagal, file dikembalikan dari backup otomatis.
- `tambahan_gaps_tu8.toml.txt`: 32 entri, masing-masing dengan keterangan bukti.
- Uji kering pada salinan toml: terbaca, 292 + 32 = 324 fungsi.

**Perbaikan ini butuh codegen ulang.** Ini pengecualian dari larangan "jangan regenerate"
di v032, karena sekarang ada bukti dan perubahan dilakukan sebagai satu batch, bukan
tambalan satu per satu.

------------------------------------------------------------------------

## 3. Keadaan saat ini

| Komponen | Status |
|---|---|
| Drive `update:` | **PASS** |
| Pemeriksaan data TU8 (`sub_821B5538`) | **Dilewati lewat hook, TERUJI** |
| Loading dan cutscene awal | **PASS** |
| Masuk gameplay | **CRASH** `0x8259C1E0` (fungsi tidak terdaftar) |
| Patch 32 gap | Disiapkan, **belum dipasang** |
| `gta4.toml` di SD | **Versi diagnostik** (3 baris diagnostik aktif) |
| Save | Tersembunyi sebagai `00000001.cadangan`, cadangan di `C:\BTNX-BACKUP\save-00000001\` |
| NRO di SD | Build dengan hook TU8 (tanpa 32 gap) |

------------------------------------------------------------------------

## 4. Langkah berikutnya (urut, satu per satu)

1. Pasang patch gap:
   ```
   mkdir C:\BTNX-PATCH-GAPS
   powershell -Command "Expand-Archive -Path \"$env:USERPROFILE\Downloads\PATCH-GAPS-TU8-32.zip\" -DestinationPath C:\BTNX-PATCH-GAPS -Force"
   powershell -ExecutionPolicy Bypass -File C:\BTNX-PATCH-GAPS\PASANG-GAPS-TU8.ps1
   ```
   Harus berakhir dengan `PASS: 32 entri ditambahkan`.
2. Cadangkan `C:\BTNX\ultimate\app\generated` yang sekarang (misalnya ke `C:\BTNX-GEN-TU8-v029`),
   karena regenerate menghapus folder itu.
3. Codegen ulang dari `C:\BTNX`:
   `powershell -ExecutionPolicy Bypass -File tools\ultimate\regenerate.ps1 -Manifest C:\BTNX\ultimate\out\gen-manifest-tu8-gaps32.json`.
   Butuh `THEFT4_PYTHON`, RAM kosong minimal 6 GB, waktu sekitar 1--2 jam. `post_codegen`
   (termasuk `direct_calls`) ikut berjalan. Hook di `main.cpp` aman karena ada di `src`.
4. Cek bahwa `0x8259C1E0` sekarang ada di `generated\renut_init.cpp`, dan bahwa
   `sub_821B5538(ctx, base)` masih dipanggil tanpa `__imp__`.
5. Build: `cd /d C:\BTNX` lalu `tools\ultimate\build_switch.bat lto` (sekitar 50 menit).
6. Cadangkan NRO SD, salin NRO baru, lalu uji New Game sampai gameplay. Kirim log.
7. Bila gameplay stabil:
   - kembalikan `gta4.toml` asli: `copy /Y C:\BTNX-BACKUP\gta4-sebelum-diagnostik.toml G:\switch\theft4-ultimate\gta4.toml`;
   - kembalikan save: `ren ...\545407F2\00000001.cadangan 00000001`;
   - uji muat save "Bleed Out".

**Skenario:**

| Bila | Maka |
|---|---|
| Crash baru `unregistered function` di alamat lain | Catat alamat dan `lr`. Kemungkinan kelas fungsi lain yang belum terpindai (misalnya rujukan lewat `lis/ori` atau tabel di dalam kode); perluas pemindaian, tetap sebagai batch |
| Macet lagi tanpa crash | Ambil quiet stall dump (toml diagnostik masih aktif), lalu jalankan `switch-cpu-profile.py` |
| Gameplay jalan tetapi ada perilaku aneh (kendaraan, populasi, ledakan) | Curigai 6 file data versi disc (`handling.dat` dan kawan-kawan) |
| Regenerate gagal | Kembalikan `generated` dari cadangan langkah 2 dan toml dari backup `sebelum-gaps32` |

------------------------------------------------------------------------

## 5. Larangan (diperbarui)

- Jangan memakai NRO atau `gta4.toml` dari port lain (gta4nx).
- Jangan menyalin `default.xexp` ke folder mana pun.
- Jangan mengubah `gta4.toml` berdasarkan dugaan. Toml diagnostik saat ini sah: tujuannya
  diagnosis, dan backup asli tersedia.
- Jangan menambal alamat satu per satu. Tambahan fungsi harus berupa batch dengan bukti per entri.
- Regenerate hanya untuk perubahan config yang terbukti (seperti 32 gap) dan selalu
  didahului pencadangan `generated`.
- Jangan menghapus backup, manifest, atau log lama.
- Jangan menjalankan build kedua di folder yang sama saat build pertama masih jalan.
- Gunakan `tools\ultimate\build_switch.bat lto` dari `C:\BTNX`, bukan `ultimate\tools\build_switch.bat`.

------------------------------------------------------------------------

## 6. Catatan terbuka

- Asal versi 6 file data yang diharapkan TU8 belum diketahui. Kemungkinannya disc revisi
  lain, DLC, atau file yang tidak ada di paket TU8 ini.
- Jalur ganda `update:\shaders\<nama>dcl\<nama>dcl\<nama>.dcl`: belum dianalisis.
- 357 gap disc yang nonaktif: belum dipetakan seluruhnya. 32 entri di atas adalah semua
  yang dirujuk lewat pointer di kode TU8.
- Tahap 4 (patch No-Flicker 1.1 / V2-9 ke alamat TU8) dan dukungan DLC belum dimulai.
  `[population] 8255E260` masih alamat 0.0.0.6.
