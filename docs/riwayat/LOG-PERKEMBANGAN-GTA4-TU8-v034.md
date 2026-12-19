# LOG PERKEMBANGAN PROYEK GTA IV TU8 --- NINTENDO SWITCH

**Versi:** 034\
**Tanggal pembaruan:** 13 Desember 2026 (sekitar pukul 20.52 WITA)\
**Proyek:** BigTheftNX-4 Beta 2 / GTA IV TU8 (0.0.8.6, PAL)\
**Status:** **GTA IV TU8 BISA DIMAINKAN DI SWITCH.** New Game, cutscene awal, lalu gameplay: berjalan,
kamera, mengemudi, masuk gedung, dan keliling kota, tanpa crash. Uji muat save lama ("Bleed Out")
**belum dilakukan**.

> Log ini adalah **tambahan** untuk v030--v033, bukan pengganti.
> Jangan menghapus log lama, backup, manifest, atau `logs-lama-*`.
> Semua file turunan game bersifat PRIBADI, jangan dibagikan.

------------------------------------------------------------------------

## 1. Ringkasan satu paragraf

Sesudah v033, patch 32 fungsi (`PATCH-GAPS-TU8-32.zip`) dipasang, codegen ulang dijalankan
dengan pencadangan `generated` lebih dulu, hasilnya diverifikasi, lalu NRO dibuild ulang.
Crash `0x8259C1E0` saat masuk gameplay hilang. Game bisa dimainkan bebas: berjalan,
mengemudi, masuk gedung, dan keliling kota. Log tidak menunjukkan crash atau error baru.
FPS saat uji (median sekitar 20) belum bisa dinilai karena toml diagnostik masih aktif.
Sesudah uji, `gta4.toml` asli dan save lama dikembalikan. Langkah berikutnya: uji
memuat save "Bleed Out".

------------------------------------------------------------------------

## 2. Kronologi sesi ini (lanjutan v033 bagian 2.9)

### 2.1 Patch 32 gap dipasang --- PASS

```
powershell -ExecutionPolicy Bypass -File C:\BTNX-PATCH-GAPS\PASANG-GAPS-TU8.ps1
Backup: C:\BTNX-BACKUP\gta4_eu_base_gaps_bulk.toml.sebelum-gaps32-20261213-183911
toml terbaca, fungsi aktif: 324 - entri baru ditemukan: 32
PASS: 32 entri ditambahkan
```

### 2.2 Cadangan kode lama sebelum codegen --- PASS

`robocopy C:\BTNX\ultimate\app\generated C:\BTNX-GEN-TU8-v029 /E`: 2 folder, 390 file,
177,39 MB, FAILED 0. Sisa disk C: 40,4 GB.
**`C:\BTNX-GEN-TU8-v029` = kode hasil codegen TU8 tanpa 32 gap** (dipakai bila perlu rollback).

### 2.3 Codegen ulang --- PASS

Dari `C:\BTNX`:
```
powershell -ExecutionPolicy Bypass -File tools\ultimate\regenerate.ps1 -Manifest C:\BTNX\ultimate\out\gen-manifest-tu8-gaps32.json
```
Hasil:
- codegen 54 detik (331 ditulis), `post_codegen` 1.063 detik;
- `gen_biquad_native`, `gen_reverb_native`, `gen_limiter_native` dibuat ulang (normal);
- `n_8296C540.h` dan `n_829BF170.h`: masing-masing 1 bentuk dipatch (normal);
- manifest: 390 file, 38.464 fungsi, gabungan `b6120b5d3d97008c`, 562 baris langkah
  → `C:\BTNX\ultimate\out\gen-manifest-tu8-gaps32.json`.

### 2.4 Verifikasi hasil codegen --- PASS

- `renut_init.cpp` memuat `{ 0x8259C1E0, sub_8259C1E0 }`.
- `renut_recomp.25.cpp`: `sub_821B5538(ctx, base);` tanpa `__imp__`, artinya hook TU8 tetap terpakai.
- Jumlah entri `{ 0x8` di `*_init.cpp`: lama **38.918**, baru **38.947**.
- `Compare-Object`: **32 alamat baru** (persis daftar patch) dan **3 alamat hilang**:

| Hilang | Kini bagian dari fungsi | Bukti |
|---|---|---|
| `0x8259BB7C` | `0x8259BB20` | target `bf` dari `0x8259BB58` di dalam fungsi itu |
| `0x825C5760` | `0x825C56F0` | target `bt` dari `0x825C5750` |
| `0x825E5CB4` | `0x825E5C90` | target `bf` dari `0x825E5CA0` |

  Ketiganya dulu potongan palsu: gapfill memotong handler native di `blr`. Pemindaian
  seluruh kode TU8 membuktikan ketiganya tidak dirujuk lewat `bl`, `lis/addi`, maupun
  word data. Rumus jumlah: 38.918 + 32 − 3 = 38.947 (cocok).

### 2.5 Build NRO --- PASS

```
cd /d C:\BTNX
tools\ultimate\build_switch.bat lto
built C:\BTNX\ultimate\app\out\switch-lto\renut.nro (fd8e338c23db-dirty, lto)
```
Peringatan `stb_image.h` dan `wmadec.c` berasal dari library pihak ketiga dan selalu muncul.

Isi build ini (perubahan source terhadap commit `fd8e338c23db`):
1. `renut_app.h`: folder `update` di sebelah NRO menjadi `update:` (patch v032).
2. `main.cpp`: hook `sub_821B5538` yang melewati pemeriksaan data TU8 (v033).
3. `gta4_eu_base_gaps_bulk.toml`: ditambah 32 fungsi TU8 (v033/v034), lalu codegen ulang.

### 2.6 Pemasangan ke SD

- NRO SD sebelumnya dicadangkan: `C:\BTNX-BACKUP\sd-theft4-ultimate-sebelum-gaps32.nro`
  (build hook TU8, tanpa 32 gap).
- NRO baru disalin ke `G:\switch\theft4-ultimate\theft4-ultimate.nro`.

### 2.7 Uji di Switch (New Game, toml diagnostik masih aktif) --- PASS

Kata pengguna: game bisa dimainkan; jalan, kamera bergerak, bawa mobil, masuk gedung, dan keliling kota.

Log `renut_001.log` (2.548 baris):
- **Tidak ada `FATAL`, `bad call`, atau `rex_crash.log`.**
- `[error]` hanya `ResolvePath(cache:\)` dan `cache1:\` (masing-masing 2 kali), sama dengan versi disc.
- Peringatan terbanyak: `SLOW: read` saat streaming peta (`brook_s.img`, `anim.img`,
  `vehicles.img`, dan lainnya); `Resolve through a view of format 3F ...` (8 kali);
  `bindless table nearly full ... idle host textures released`. Semuanya perilaku streaming biasa, bukan crash.
- FPS per 10 detik (36 laporan): minimum 11,29, median 20,38, maksimum 30,04.
  **Belum bisa dinilai**: toml diagnostik masih aktif (profiler CPU, stack sampling, dan
  pengawas macet yang menulis 481 rekaman ke `banjo_profiler.log` sebesar 7,4 MB).

### 2.8 Pemulihan sesudah uji --- PASS

- `gta4.toml` asli dikembalikan dari `C:\BTNX-BACKUP\gta4-sebelum-diagnostik.toml`.
  Cek: hanya `11:switch_profile_stacks = false`; baris diagnostik hilang.
- Save:
  - folder `00000001` hasil New Game TU8 (30/12/2025 23:50) → **`00000001.baru`** (disimpan);
  - `00000001.cadangan` → `00000001`; isinya `SGTA400` dan `SGTA412` lengkap dengan `__thumbnail.png`.
  - Cadangan save di PC tetap ada: `C:\BTNX-BACKUP\save-00000001\`.
- Catatan: drive SD harus terpasang sebagai `G:` sebelum menjalankan perintah. Galat
  "The system cannot find the drive specified" berarti SD belum terpasang, dan tidak ada yang berubah.

------------------------------------------------------------------------

## 3. Keadaan saat ini

| Komponen | Status |
|---|---|
| Tahap 1 (rebuild disc dari source) | Selesai |
| Tahap 2 (persiapan TU8) | Selesai |
| Tahap 3 (TU8 jalan di Switch) | **Hampir selesai**: New Game sampai gameplay PASS; uji muat save belum |
| NRO di SD | Build hook TU8 + 32 gap (§2.5) |
| `gta4.toml` di SD | **Asli** (diagnostik sudah dimatikan) |
| Save di SD | Asli di `00000001`; sesi TU8 di `00000001.baru` |
| 6 file data versi disc (`handling.dat`, `popcycle.dat`, `explosionfx.dat`, `action_table.csv`, `pedpersonality.dat`, `scenarios.ipl`) | Dipakai karena pemeriksaan TU8 dilewati. Belum terlihat masalah; tetap diamati |
| Tahap 4 (patch No-Flicker 1.1 / V2-9 ke TU8) | Belum dimulai |
| Tahap 5 (DLC TLAD / TBoGT) | Belum dimulai |

### Lokasi cadangan penting (tambahan v033--v034)

| Cadangan | Isi |
|---|---|
| `C:\BTNX-BACKUP\main.cpp.sebelum-tu8cek-20261213-173233` | `main.cpp` sebelum hook TU8 |
| `C:\BTNX-BACKUP\gta4_eu_base_gaps_bulk.toml.sebelum-gaps32-20261213-183911` | toml gap sebelum 32 entri |
| `C:\BTNX-GEN-TU8-v029\` | `generated` TU8 sebelum 32 gap |
| `C:\BTNX-BACKUP\sd-theft4-ultimate-sebelum-tu8cek.nro` | NRO SD sebelum hook TU8 |
| `C:\BTNX-BACKUP\sd-theft4-ultimate-sebelum-gaps32.nro` | NRO SD dengan hook TU8, tanpa 32 gap |
| `C:\BTNX-BACKUP\gta4-sebelum-diagnostik.toml` | `gta4.toml` asli |
| `C:\BTNX-BACKUP\save-00000001\` | save asli (`SGTA400`, `SGTA412`) |
| `C:\BTNX-BACKUP\daftar-fungsi-tu8.txt` | daftar fungsi TU8 sebelum 32 gap (38.918) |
| `C:\BTNX-BACKUP\profil-tu8.txt` | profil CPU saat loading loop (bukti `sub_821B5538`) |

------------------------------------------------------------------------

## 4. Langkah berikutnya

1. **Uji muat save "Bleed Out"** (sedang berjalan): Load Game, main sekitar 5 menit, kirim
   log, nilai kelancarannya dibanding versi disc.

   | Bila | Maka |
   |---|---|
   | Termuat dan bisa bermain | Tahap 3 selesai |
   | Macet di loading save | Nyalakan lagi toml diagnostik (3 baris v033) dan ambil rekaman |
   | Crash | Kirim `rex_crash.log`; bila `unregistered function`, perluas pemindaian fungsi sebagai batch |

2. Ukur FPS dengan toml asli di lokasi yang sama dengan versi disc. Bandingkan dengan log
   disc 11 Desember (versi disc stabil sekitar 30 fps).
3. Tahap 4: petakan alamat patch No-Flicker 1.1 / V2-9 ke TU8 (bayangan LOD `8260EF60`,
   refleksi `8260BC80`, audio loop `828932B8`, gain 1.78, shader AA, pengaturan `gta4.toml`,
   kepadatan populasi `[population] 8255E260` yang masih alamat 0.0.0.6).
4. Tahap 5: dukungan DLC (`xam_content.cpp`, `title_update.cpp`, shader episode dari rpf DLC).

------------------------------------------------------------------------

## 5. Larangan (sama dengan v033)

- Jangan memakai NRO atau `gta4.toml` dari port lain (gta4nx).
- Jangan menyalin `default.xexp` ke folder mana pun.
- Jangan mengubah `gta4.toml` berdasarkan dugaan.
- Jangan menambal alamat satu per satu. Tambahan fungsi harus berupa batch dengan bukti per entri.
- Regenerate hanya untuk perubahan config yang terbukti, dan selalu didahului pencadangan `generated`.
- Jangan menghapus backup, manifest, atau log lama.
- Jangan menjalankan build kedua di folder yang sama saat build pertama masih jalan.
- Build dengan `tools\ultimate\build_switch.bat lto` dari `C:\BTNX`.

------------------------------------------------------------------------

## 6. Catatan terbuka

- Asal versi 6 file data yang diharapkan TU8 belum diketahui.
- Jalur ganda `update:\shaders\<nama>dcl\<nama>dcl\<nama>.dcl`: belum dianalisis, belum terlihat dampaknya.
- 8 handler pengecualian TU8 (`827AD180`, `82923330`, `82A00AEC`, `82A04D00`, `82A08EE8`,
  `82A16C68`, `82A183D0`, `82A18548`) sengaja tidak ditambahkan; hanya dipakai saat ada
  exception. Perhatikan bila muncul crash yang menyebut alamat ini.
- 357 gap disc yang nonaktif belum dipetakan seluruhnya. Yang dirujuk lewat pointer sudah
  ditangani; sisanya tidak terbukti dipakai.
