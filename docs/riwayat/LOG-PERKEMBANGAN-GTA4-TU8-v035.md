# LOG PERKEMBANGAN PROYEK GTA IV TU8 --- NINTENDO SWITCH

**Versi:** 035\
**Tanggal pembaruan:** 13 Desember 2026 (sekitar pukul 22.05 WITA)\
**Proyek:** BigTheftNX-4 Beta 2 / GTA IV TU8 (0.0.8.6, PAL)\
**Status:** **GTA IV TU8 + THE LOST AND DAMNED + THE BALLAD OF GAY TONY BISA DIMAINKAN DI SWITCH.**
Ketiganya masuk gameplay tanpa crash, memakai NRO yang sama (belum ada build baru sejak v034).

> Log ini adalah **tambahan** untuk v030--v034, bukan pengganti.
> Jangan menghapus log lama, backup, manifest, atau `logs-lama-*`.
> Semua file turunan game (rpf, update, DLC, generated, deko3d_glsl.bin) bersifat PRIBADI, jangan dibagikan.

------------------------------------------------------------------------

## 1. Ringkasan satu paragraf

Sesudah v034, uji memuat save "Bleed Out" berhasil (Tahap 3 selesai). Tahap 4 (port No-Flicker 1.1 /
V2-9) dipersempit atas keputusan pengguna: hanya perbaikan kedip dan audio +5 dB yang dipertahankan;
shader V2-8/9, subtitle paksa, batas jarak 600 m, perubahan rpf, pengurangan pantulan/bayangan, dan
perubahan mesin audio dibuang. Rpf di SD dikembalikan ke asli (pembalikan XOR patch 1.1, terverifikasi
CRC). Patch gyro dibuat (belum dipasang/build). Tahap 5 (DLC): kedua paket DLC disalin ke folder `dlc`
di SD dan terbaca tanpa build. Loading episode macet karena decoder LZX native port (`gta4_hand_lzx`)
gagal pada data episode; dimatikan lewat toml, lalu TLAD dan TBoGT masuk gameplay. Sisa masalah DLC:
teks episode tampil dalam bahasa Portugis.

------------------------------------------------------------------------

## 2. Keputusan pengguna (berlaku ke depan)

**Dipertahankan:** `blur_renut_stack_surface_headers = true`, `banjo_renut_all_surface_headers = true`
(perbaikan kedip), `audio_stereo_frame_gain = 1.78` (audio +5 dB). Ketiganya sudah ada di gta4.toml SD
(baris 27, 33, 34 saat dicek).

**Dibuang:** shader V2-8/V2-9 (jaket Niko terlalu mengkilap), subtitle paksa (dicurigai mengganggu
cutscene), batas jarak pandang 600 m, semua perubahan `common.rpf` / `xbox360.rpf`, pengurangan detail
pantulan dan bayangan, semua perubahan mesin audio (40 Hz dsb.).

**Masalah yang harus diselesaikan:** pop-in; tekstur kadang tidak muncul / hilang saat kamera bergerak;
subtitle tanpa merusak misi; cahaya makin terang tergantung posisi/gerak kamera; (baru) teks DLC Portugis.

**Fitur yang ditambah:** gyroscope (mode A = hanya saat membidik ZL, plus pilihan menu Off / While
aiming / Always); ikon tombol Switch menggantikan Xbox 360 (tanpa mengubah rpf).

**Rilis komunitas:** disepakati paket tanpa file game (NRO + source GPL + toml + panduan + skrip
pemeriksa); pemain memakai dump game, TU8, dan DLC milik sendiri. Dibuat setelah tes gabungan lolos.

------------------------------------------------------------------------

## 3. Kronologi sesi ini

### 3.1 Uji muat save "Bleed Out" --- BERHASIL
Memuat save lama di build TU8 dan bisa dimainkan.

### 3.2 Inventaris NoFlicker Plus 1.1
Patcher mengubah: NRO (offset Beta 2, tidak berlaku untuk build TU8), `xbox360.rpf` (5 bagian),
`common.rpf` (4 bagian), `deko3d_glsl.bin`, dan menulis gta4.toml. Patch NRO 1.1: subtitle default,
LOD bayangan 8260EF60 0.55, LOD pantulan 8260BC80 0.5, gain audio untuk semua frame, loop audio
828932B8 15→25 ms. Semua kunci toml 1.1 ada di source TU8 (dicek).

### 3.3 Rpf dikembalikan ke asli --- PASS
- Skrip `CEK-RPF.ps1` (versi 3; versi 1 gagal karena `0xFFFFFFFF` di PowerShell 5, versi 2 salah
  karena `$r`/`$R` dianggap sama oleh PowerShell).
- Hasil cek: keempat rpf (SD dan `C:\BTNX\ultimate\app\assets`) DIPATCH 1.1.
- `-Pulihkan` menulis salinan asli ke `C:\BTNX-RPF-ASLI\SD\` dan `\ASSETS\`; salinan SD dan ASSETS
  identik (`fc /b`).
- Rpf hasil patch dari SD dicadangkan ke `C:\BTNX-BACKUP\rpf-sd-noflicker11\`.
- Rpf asli disalin ke SD; cek ulang: SD xbox360 ASLI 5/5, common ASLI 4/4.
- `app\assets` **belum** dipulihkan (dipakai build sebagai sumber shader, `RENUT_ASSETS_DIR`);
  pulihkan dengan cadangan sebelum build ulang yang menyentuh shader.

### 3.4 Patch gyro dibuat --- BELUM DIPASANG
- `PATCH-GYRO.zip` = `PASANG-GYRO.ps1` + `gta4_gyro.cpp`.
- Menambah `app\src\gta4_gyro.cpp` dan satu baris di `app\CMakeLists.txt` setelah
  `src/gamer_picture.cpp` (cadangan otomatis, BOM dipertahankan).
- Memakai `rex::kernel::xam::g_after_input_state` (titik sambung input SDK) dan `SetGameMenuRows`
  (baris menu Settings di bawah Xbox layout).
- Kunci: `gta4_gyro_mode` (0/1/2, bawaan 1), `gta4_gyro_sensitivity` (%, bawaan 100),
  `gta4_gyro_invert_x/_y`, `gta4_gyro_yaw_axis` (bawaan 1 = y), `gta4_gyro_pitch_axis` (bawaan 0 = x),
  `gta4_gyro_min_output` (bawaan 4000), `gta4_gyro_log`.
- Hanya dicek sintaks dengan header SDK; belum dikompilasi dengan devkitPro. Arah sumbu/tanda
  belum diuji.

### 3.5 DLC dipasang --- TANPA BUILD
- Pencarian (`CARI-DLC.ps1`) menemukan di
  `C:\BTNX-UPDATE\dlc\content\0000000000000000\545407F2\00000002\`:
  `730818697C2367FB739AFDDDAB22183F91F166D654` (TBoGT, 1919 MB) dan
  `857A8EB9668061FBCA5BDAE398574AFC11274A3854` (TLAD, 1828 MB), keduanya CON, title 545407F2, tipe 2.
- Disalin ke `G:\switch\theft4-ultimate\dlc\` (robocopy, Copied 2, FAILED 0).
- NRO TU8 sudah membaca folder `dlc` (`deadpool_dlc_enabled` bawaan true; paket dibaca di tempat).
- Hasil: menu pilihan episode muncul; `XamContentCreate` e1/e2 result 0.

### 3.6 Loading episode berulang --- PENYEBAB DITEMUKAN
- Gejala: TLAD dan TBoGT loading screen berulang.
- Log: `[gta4-lzx] the native LZX decoder is OFF ... native decode failed (alone)` saat membaca
  `nj_01.img` (TLAD, sekitar 5,4 MB) / `nj_02.img` (TBoGT).
- Profil (`profil-dlc1.txt`, `switch_profile_stacks` + `banjo_cpu_profiler`): thread `G 8284C5E8`
  berputar di `NtReadFile` / `StfsContainerFile::ReadSync` / `lzxd_decompress`.
- `stfs_read_verify`: 512 pembacaan paket, 0 berbeda (pembaca STFS bukan penyebab).
- Source `gta4_lzx_native.cpp`: setelah 4096 frame terverifikasi, native bekerja sendiri dan state
  jendela LZX game menjadi basi; saat native gagal, "game status 1" adalah status buatan port, game
  melanjutkan dengan state basi dan gagal terus.
- Perbaikan: `gta4_hand_lzx = false` di gta4.toml (lewat `SET-KEY.ps1`).

### 3.7 Uji DLC sesudah perbaikan --- BERHASIL
- Log: `gta4_hand_lzx: off`; tidak ada kegagalan LZX, tidak ada error fatal.
- TLAD: masuk gameplay, naik motor, putar kamera, keliling kota.
- TBoGT: berjalan.
- Masalah baru: teks episode dalam bahasa Portugis (game utama `language: 1`, `american.gxt`).

### 3.8 Diagnostik dimatikan --- PASS
`switch_profile_stacks = false`, `banjo_cpu_profiler = false`, `banjo_stall_watch_quiet_seconds = 0`,
`stfs_read_verify = false`. `gta4_hand_lzx = false` dipertahankan.

------------------------------------------------------------------------

## 4. Keadaan SD sekarang (`G:\switch\theft4-ultimate\`)

- `theft4-ultimate.nro`: build v034 (hook cek data TU8 + 32 gap). Belum ada build baru.
- `gta4.toml`: asli + `gta4_hand_lzx = false` (baris 98) + 4 kunci diagnostik bernilai mati
  (baris 95--97 dan baris 11), semua di atas `[input_p1]` (baris 99).
- `game_root\common.rpf`, `xbox360.rpf`: ASLI (terverifikasi).
- `dlc\`: 2 paket (TBoGT, TLAD).
- `update\`: 15 file TU8 (tidak berubah).

## 5. Cadangan baru (PC)

- `C:\BTNX-RPF-ASLI\SD\` dan `\ASSETS\` --- rpf asli hasil pembalikan.
- `C:\BTNX-BACKUP\rpf-sd-noflicker11\` --- rpf SD versi patch 1.1.
- `C:\BTNX-BACKUP\gta4.toml.sebelum-*` --- satu cadangan untuk setiap perubahan toml.
- `C:\BTNX-BACKUP\log-dlc1\`, `log-dlc2\`, `profil-dlc1.txt`.

## 6. Alat baru

- `CEK-RPF.ps1` (cek / `-Pulihkan` rpf 1.1).
- `CARI-DLC.ps1` (cari paket Xbox 360 GTA IV di semua drive, hanya membaca).
- `DIAG-ON.ps1` (nyalakan 4 kunci diagnostik).
- `SET-KEY.ps1` (atur satu kunci gta4.toml di atas tabel pertama, selalu dengan cadangan).

------------------------------------------------------------------------

## 7. Langkah berikutnya

1. Pasang `PATCH-GYRO.zip` (`PASANG-GYRO.ps1`), lalu build `tools\ultimate\build_switch.bat lto`
   dari `C:\BTNX`. Uji arah sumbu dengan `gta4_gyro_log = true`.
2. Bahasa Portugis di DLC: jejak file teks episode lewat `masseffect_io_trace_file`, lalu cari jalur
   bahasa episode (locale / urutan tabel).
3. Ikon tombol Switch tanpa mengubah rpf.
4. Pop-in, tekstur hilang, cahaya makin terang: perlu log gameplay khusus.
5. Subtitle tanpa merusak misi.
6. (Tidak mendesak) Perbaikan permanen decoder LZX native untuk data episode.
