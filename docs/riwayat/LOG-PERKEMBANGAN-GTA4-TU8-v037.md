# LOG PERKEMBANGAN PROYEK GTA IV TU8 --- NINTENDO SWITCH

**Versi:** 037\
**Tanggal pembaruan:** 14 Desember 2026 (sekitar pukul 13.05 WITA)\
**Proyek:** BigTheftNX-4 Beta 2 / GTA IV TU8 (0.0.8.6, PAL)\
**Status:** Fase A terpasang dan lolos uji (gyro, opsi LOD, audio +5 dB, isi NoFlicker 1.1 lewat rpf 1.1).
Fase B berjalan: audio 40 Hz dan pengenal mixer TU8 **dipatch langsung di NRO** (sedang diuji di Switch);
build B2+B3 (hook audio 40 Hz + pengenal thread TU8) **sedang berjalan**.

> Log ini adalah **tambahan** untuk v030--v036, bukan pengganti.
> Jangan menghapus log lama, backup, manifest, atau `logs-lama-*`.
> Semua file turunan game bersifat PRIBADI, jangan dibagikan (rpf, `deko3d_glsl.bin`, `switch_icons.bin`, DLC).

------------------------------------------------------------------------

## 1. Ringkasan satu paragraf

Build Fase A selesai dan terpasang. Usaha menempelkan warna 1.1 lewat overlay baca gagal (game membaca
`timecyc*.dat` sepotong-sepotong, campuran file asli/1.1 membuat layar hitam), lalu atas permintaan pengguna
seluruh isi NoFlicker 1.1 dipasang dengan rpf 1.1 dari cadangan (termasuk batas jarak pandang 600 m).
Bayangan 55 % dan pantulan 50 % jadi bawaan. SD dirapikan (±516 MB dipindah ke PC). Uji stok menunjukkan
kota 14--20 FPS, GPU dan CPU sama-sama penuh; resolusi dinamis tidak menolong (GPU tidak bergantung jumlah
piksel) dan dimatikan lagi. Pengguna memutuskan memakai clock **1428 / 614 / 1600**: kota 22--31 FPS.
Ditemukan penyebab utama suara kresek: pengenal thread port masih memakai alamat disc, sehingga mixer TU8
(`G 821909D0`) berjalan di prioritas 0x3B. Audio 40 Hz dan pengenal mixer dipatch langsung di NRO untuk diuji;
perbaikan lengkap (ketiga thread + hook 40 Hz dengan menu) masuk build yang sedang berjalan.

------------------------------------------------------------------------

## 2. Kronologi sesi ini (lanjutan v036)

### 2.1 Build Fase A --- PASS, terpasang
- Hasil: `renut.nro` 75.333.343 B, ELF `renut` 98.166.840 B (14/12 11:00), build `fd8e338c23db-dirty (lto)`.
- Cadangan: NRO gyro di SD -> `C:\BTNX-BACKUP\sd-theft4-ultimate-gyro-sebelum-faseA.nro`;
  pasangan Fase A -> `C:\BTNX-BACKUP\renut-faseA.nro` dan **`renut-faseA.elf`** (untuk menamai profil).
- `audio_stereo_frame_gain_all = true` (baris 103) --- PASS.

### 2.2 Tampilan 1.1 lewat overlay --- GAGAL, dibatalkan
- Data 1.1 di `xbox360.rpf` = raw deflate. Isinya: `timecyc.dat` (warna Ap84, FogSt 300/420, FarClp 600),
  `timecyclemodifiers.dat`, `...2.dat`, `...3.dat`. `common.rpf` 1.1: `explosionfx.dat`, `vehiclefx.dat`,
  `procedural.dat`, `taskparams.txt`.
- `switch_icons.bin` 5 entri (ikon + timecyc dengan FarClp asli + 3 modifier) dibuat dan diuji.
- Hasil di Switch: **layar hitam setelah logo Rockstar** (thread utama 99 %, tanpa baca file).
  Hanya ikon dan `timecyclemodifiers2` yang tertempel; game membaca file lain sepotong-sepotong, jadi kode
  overlay (hanya menempel pada baca utuh) melewatinya. Campuran asli/1.1 diduga penyebab macet.
- Dibuktikan: dengan `switch_icons.bin` lama (ikon saja) game normal. Cadangan:
  `C:\BTNX-BACKUP\switch_icons-sebelum-tampilan11.bin` (14.233 B, terpasang lagi).

### 2.3 Isi NoFlicker 1.1 lewat rpf 1.1 --- PASS (atas permintaan pengguna)
- Robocopy biasa dilewati (ukuran+jam sama), dipaksa dengan `/IS`; `fc /b` SAMA dengan
  `C:\BTNX-BACKUP\rpf-sd-noflicker11\`, dan BEDA dari `C:\BTNX-RPF-ASLI\SD\` (benar versi 1.1).
- Isi yang ikut: warna Ap84, kabut jauh, **jarak pandang 600 m**, ledakan/asap/sampah lebih ringan, ikon Switch.
- `gta4_shadow_lod_percent = 55`, `gta4_reflection_lod_percent = 50` --- PASS (log: `[lod] ... 0.55 / 0.50`).
- Pengguna: warna, ikon, menu sesuai. Rpf asli tetap di `C:\BTNX-RPF-ASLI\SD\`.

### 2.4 Perapian SD --- PASS (FAILED 0 di semua robocopy)
Dipindah (bukan dihapus) ke `C:\BTNX-BACKUP\sd-arsip-20261214\`: `cadangan\` (7 NRO/glsl lama, 364 MB),
`cache-lama-v29\` (61,5 MB), `sessioni\` 0001--0049 (90,8 MB), `logs-lama-20261213-021408\`,
`logs-lama-20261213-055833\`, `gta4cadangan.toml`, `cache\*.lama*`. Ruang kosong SD 14,08 -> 14,64 GB.
Tidak disentuh: game_root, dlc, update, renut (save, termasuk `00000001.baru`), NRO, toml, shader, logs.

### 2.5 Pengukuran dan riset
- Stok, rpf asli: kota 13--19 FPS, GPU 48--51 ms, render 50--58 ms, CPU ~395 %.
- Stok, rpf 1.1: draw/frame turun ~30 %, kota 14--20 FPS, GPU 43--50 ms, render 38--48 ms.
- Suara kresek **bukan** clipping (0 sampel saturasi); audio "requests without data" 600--1000 / 10 s saat CPU penuh.
- Riset Switch Lite (Tegra X1 16 nm, 3 inti A57 untuk game + 1 sistem, GPU Maxwell 256 core 460 MHz handheld,
  21,3 GB/s): huge pages sudah dipakai port; sasaran tersisa = kurangi kerja (load/store berat, panggilan
  tak langsung, bandwidth), FP16 GPU kemungkinan tidak didukung compiler uam/nouveau.
- Profil 1.1 dinamai dengan `renut-faseA.elf`: thread render 49,8 % menunggu; panas tersebar. Fungsi game
  terberat: `sub_82A23370` (streamer, ~13 % satu inti), `sub_821997F8` (mixer, ~7 %),
  `sub_829134C8/82914758/82919810` (mesin audio), `sub_821D6260/8228C590` (TaskWkr).

### 2.6 Resolusi dinamis --- dicoba, lalu DIMATIKAN
- `banjo_renut_dynamic_resolution_handheld = true` (baris 13): turun ke 648 lalu 540 baris, **GPU tetap ±45 ms**.
  Kesimpulan: beban GPU dari geometri/jumlah draw (±2.800/frame), bukan piksel. Dikembalikan `false` --- PASS.

### 2.7 Clock baru (keputusan pengguna)
- **1428 / 614 / 1600** menggantikan target "stok". Kota 22--31 FPS (rata-rata ±26), GPU 31--34 ms,
  render 23--34 ms, CPU masih 370--398 %. Audio kurang data turun ke 80--640 / 10 s.

### 2.8 Audio 40 Hz --- dipatch di NRO, PASS
- Loop audio TU8 `sub_82902420` (disc `828932B8`): target 15 ms (float `8209B3AC` = 15.0, double `82070E48`).
- Di NRO Fase A, fungsi di ELF `0x10ed850` (1.964 B). Empat instruksi diganti 15 -> 25 (sama pola dengan 1.1):

| Offset NRO | Asli | Baru |
|---|---|---|
| `0x10eddf4` | `1e25d01e` fmov s30, #15.0 | `1e27301e` #25.0 |
| `0x10eddfc` | `d2e805c3` mov x3, 15.0 (double) | `d2e80723` 25.0 |
| `0x10ede40` | `1e65d01f` fmov d31, #15.0 | `1e67301f` #25.0 |
| `0x10edee4` | `1e75d01f` fmov d31, #-15.0 | `1e77301f` #-25.0 |

- Script `PATCH-AUDIO-NRO.py` (bisa `--batal`). Cadangan: `C:\BTNX-BACKUP\theft4-ultimate-sebelum-audio40-20261214-121902.nro`.
  SHA-256 setelah patch `010B0120...AF0B40`.

### 2.9 Penyebab kresek: pengenal thread memakai alamat disc
- `app\src\cpu\gta4_threads_rules.h` mengenali peran dari alamat. Render/TaskWkr/AnimWkr sudah TU8; mixer
  (`0x82169400`), RAGE Audio (`0x828935C0`), streamer (`0x827DE808`) masih disc. Di TU8 ketiganya jadi
  `guest_misc` di 0x3B (log: `G 821909D0`, `G 82902728`, `G 8284C5E8`); hook `gta4_xaudio_threads.cpp` pada
  `sub_82169400` tidak pernah jalan (tidak ada baris `[gta4] XAudio`).
- Kunci di `gta4.toml` yang akan berlaku setelah dikenali: `t4_prio_mixer = 42` (0x2A), `t4_core_mixer = 0`,
  `t4_core_rage_audio = 2` (inti 3 saja), `t4_prio_streamer = 46` (0x2E), `t4_core_streamer = 3`.

### 2.10 Pengenal mixer --- dipatch di NRO, PASS (sedang diuji)
- Fungsi di-inline ke `rex::system::XThread::Execute`. Mixer dibandingkan langsung (`cmp`), jadi aman diganti:

| Offset NRO | Asli | Baru | Keterangan |
|---|---|---|---|
| `0x404970/74` | `52928000 72b042c0` | `52813a00 72b04320` | cmp mixer 82169400 -> 821909D0 |
| `0x404ee4/e8` | `52928000 72b042c0` | `52813a00 72b04320` | cmp kedua (peon ikut +0xC8 = 82190A98) |
| `0x4060ac/b0` | `5292801a 72b042da` | `52813a1a 72b0433a` | label mixer |
| `0x406098/9c` | `5292991a 72b042da` | `5281531a 72b0433a` | label peon 821694C8 -> 82190A98 |

- RAGE Audio dan streamer **tidak** dipatch: dicocokkan lewat pohon perbandingan nilai byte-swap
  (mis. `0xC0358982` = bswap `828935C0`); mengganti angka bisa merusak urutan pohon. Menunggu build.
- Script `PATCH-MIXER-NRO.py` (bisa `--batal`). Cadangan: `C:\BTNX-BACKUP\theft4-ultimate-sebelum-mixer-20261214-125641.nro`.
  SHA-256 setelah patch `69DD4A57...9176A3`.

### 2.11 Source untuk build B2+B3 --- PASS, build berjalan
- `app\src\gta4_tu8_options.cpp`: hook `sub_82902420` (mengukur satu putaran, tidur sampai periode
  `gta4_audio_engine_hz`), baris menu "Audio engine rate" 66/50/40 Hz, log `[audio-rate]`. Kode generate tidak diubah.
- `app\src\cpu\gta4_threads_rules.h`: tambah `kXAudioSupervisorTu8 = 0x821909D0`, case `0x82902728` (RAGE Audio),
  `0x8284C5E8` (streamer); alamat disc tetap. Cadangan: `C:\BTNX-BACKUP\fase-b3-20261214-124854\`.
- `direct_calls.py --redo`: 106.720 panggilan, 1.300 alamat hook, 0 file berubah.
- Build `tools\ultimate\build_switch.bat lto` dimulai ±12.55.

------------------------------------------------------------------------

## 3. Keadaan sekarang

| Hal | Isi |
|---|---|
| NRO di SD | Fase A + audio 40 Hz + pengenal mixer (SHA `69DD4A57...`), dipasangkan dengan `renut-faseA.elf` |
| rpf | NoFlicker 1.1 (`xbox360.rpf`, `common.rpf`); asli di `C:\BTNX-RPF-ASLI\SD\` |
| Shader | `deko3d_glsl.bin` AA V2-9 (1538 shader) |
| toml penting | gain_all true, shadow 55, reflection 50, dynamic res handheld false, t4_prio_mixer 42 |
| Clock | 1428 / 614 / 1600 (keputusan pengguna 14/12) |
| Build | B2+B3 sedang berjalan |

------------------------------------------------------------------------

## 4. Langkah berikutnya

1. Hasil uji patch mixer di Switch: kresek hilang? Log harus berisi `T4 Mixer ... priority 0x2A`.
2. Build selesai: simpan `renut-faseB3.nro` + `renut-faseB3.elf`, pasang NRO (patch NRO tertimpa, itu benar),
   setel `gta4_audio_engine_hz = 40`, cek log `[audio-rate]`, `T4 Mixer` 0x2A, `T4 RageAudio`, `T4 Streamer` 0x2E.
3. Ukur dengan protokol tetap (Bleed Out, 30 s diam, 60 s berdiri, 60 s berkendara).
4. Uji biaya AA (sekali tanpa `deko3d_glsl.bin`).
5. B4: `sub_82A23370` (streamer), `sub_821997F8` (mixer), lalu sisi port `MarkedDelta`/`QueueDraw`.
6. B5 opsi kepadatan (bawaan 100 %), B6 LZX native.
7. Bug tercatat: hitch 300--900 ms, pop-in/tekstur, cahaya makin terang, teks DLC Portugis (pakai DLC asli),
   sensitivitas gyro.
8. Uji tamat bertahap per kelompok misi, cadangkan save tiap sesi, kirim `rex_crash.log` bila crash.
9. Paket rilis komunitas tanpa file game.
