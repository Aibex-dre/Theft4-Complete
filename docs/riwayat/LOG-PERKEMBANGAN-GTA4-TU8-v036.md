# LOG PERKEMBANGAN PROYEK GTA IV TU8 --- NINTENDO SWITCH

**Versi:** 036\
**Tanggal pembaruan:** 13 Desember 2026 (sekitar pukul 22.25 WITA)\
**Proyek:** BigTheftNX-4 Beta 2 / GTA IV TU8 (0.0.8.6, PAL)\
**Status:** GTA IV TU8, The Lost and Damned, dan The Ballad of Gay Tony bisa dimainkan (lihat v035).
Patch gyro **terpasang di source**; build gyro **sedang berjalan** (hasil belum diterima).

> Log ini adalah **tambahan** untuk v030--v035, bukan pengganti.
> Jangan menghapus log lama, backup, manifest, atau `logs-lama-*`.
> Semua file turunan game bersifat PRIBADI, jangan dibagikan.

------------------------------------------------------------------------

## 1. Ringkasan satu paragraf

Sesudah v035, kunci diagnostik dimatikan, patch gyro dipasang ke source (PASS), dan build LTO dimulai.
Rencana kerja disepakati dalam dua fase: **Fase A** = paket "NoFlicker TU8" (port NoFlicker 1.1 / V2-9
ke TU8 dengan perubahan sesuai keinginan pengguna, termasuk shader AA V2-8/9), satu patch dan satu build,
lalu uji bermain; **Fase B** = dorongan ke 30 FPS setelah Fase A lolos uji. Clock tidak dinaikkan.

------------------------------------------------------------------------

## 2. Kronologi sesi ini (lanjutan v035)

### 2.1 Diagnostik dimatikan --- PASS
Lewat `SET-KEY.ps1` (masing-masing dengan cadangan `C:\BTNX-BACKUP\gta4.toml.sebelum-<kunci>-20261213-2205xx`):

```
Baris 11: switch_profile_stacks = false
Baris 95: banjo_cpu_profiler = false
Baris 96: banjo_stall_watch_quiet_seconds = 0
Baris 97: stfs_read_verify = false
Baris 98: gta4_hand_lzx = false      (dipertahankan, syarat DLC jalan)
Baris 99: [input_p1]
```

### 2.2 Patch gyro dipasang --- PASS

```
powershell -ExecutionPolicy Bypass -File C:\BTNX-PATCH-GYRO\PASANG-GYRO.ps1
Cadangan CMakeLists : C:\BTNX-BACKUP\CMakeLists.txt.sebelum-gyro-20261213-221341
CMakeLists SHA-256  : E04073504A06F14F...7CF688 -> 77749C83DEB27681...014951
File baru           : C:\BTNX\ultimate\app\src\gta4_gyro.cpp  (8228 byte)
Baris 227: src/gta4_gyro.cpp  # theft4-tu8 (2026-12-13): gyro aiming (...)
PASS
```

Folder `generated` tidak disentuh (tidak perlu regenerate).

### 2.3 Build gyro --- SEDANG BERJALAN

```
cd /d C:\BTNX
tools\ultimate\build_switch.bat lto
```

Kode gyro baru dicek sintaks terhadap header SDK, belum pernah dikompilasi dengan devkitPro.
Bila error compile dari `gta4_gyro.cpp`, perbaiki dari pesan error, jangan menebak.
Cara batal: hapus baris 227 dengan memulihkan `C:\BTNX-BACKUP\CMakeLists.txt.sebelum-gyro-20261213-221341`
lalu pindahkan `app\src\gta4_gyro.cpp` ke `C:\BTNX-BACKUP`.

### 2.4 Pembahasan: apa saja yang tidak perlu build
- Subtitle: pakai pengaturan subtitle di menu game sendiri (bukan subtitle paksa 1.1).
- Penyetelan gyro, investigasi bahasa DLC (`masseffect_io_trace_file`), log pop-in/tekstur/cahaya:
  cukup toml.
- Mungkin tanpa build: `language = "English"` untuk bahasa DLC; kunci streaming/memori untuk pop-in;
  ikon Switch lewat folder `update`.
- Perlu build: gyro, perbaikan decoder LZX native, perbaikan kode lainnya.

Tes tanpa PC yang disarankan selama build: subtitle dari menu game (satu cutscene + satu misi pendek);
menu L+R+Up Language = English lalu masuk TLAD. **Hasil belum diterima.**

### 2.5 Perbandingan dengan NoFlicker 1.1 / V2-9
NRO 1.1 / V2-9 dibuat untuk Beta 2 disc dan tidak bisa dipakai untuk TU8; semua patch kodenya harus
dibuat ulang dengan alamat TU8 yang dibuktikan. Rekomendasi: model "pilihan di menu, mati secara
bawaan" untuk patch yang mengurangi kualitas, supaya satu paket cocok untuk semua pemain tanpa patcher.

------------------------------------------------------------------------

## 3. Rencana yang disepakati

### Fase A --- paket "NoFlicker TU8" (satu patch, satu build, lalu uji bermain)

| No | Isi | Cara | Status |
|---|---|---|---|
| A1 | Gyro (saat membidik + menu) | source baru | terpasang, build berjalan |
| A2 | Perbaikan kedip | toml | aktif |
| A3 | Audio +5 dB untuk semua frame | hook di source SDK (`downmix.cpp`) | belum |
| A4 | Shader AA V2-8/9 | 5 pixel shader; dicek dulu hash-nya ada di TU8 | belum |
| A5 | Bayangan 55%, pantulan 50%, audio 40 Hz | pilihan menu, **mati secara bawaan**; alamat TU8 dicari dari disc 8260EF60 / 8260BC80 / 828932B8 | belum |
| A6 | Ikon tombol Switch | tanpa mengubah rpf (folder `update` atau NRO) | belum |
| A7 | Bahasa DLC (Portugis) diperbaiki | tes toml dulu, lalu kode bila perlu | belum |

Tidak masuk: perubahan rpf (warna, kabut, batas 600 m) dan subtitle paksa.
Catatan A4: pengguna sebelumnya menilai jaket Niko terlalu mengkilap dengan shader ini; bila tetap
terasa, kembalikan `deko3d_glsl.bin` dari cadangan. Shader yang hash-nya tidak ada di TU8 dilaporkan,
tidak dipaksakan.

Uji gyro dilakukan **terpisah lebih dulu** (sebelum A3--A7 digabung), supaya masalah bisa dilacak.

### Fase B --- menuju 30 FPS stabil (setelah Fase A lolos uji)

Diagnosis: bottleneck **CPU**. GPU sekitar 18,6 ms per frame di 720p (batas 33 ms). CPU sekitar
360% dari 400%: Main XThread sekitar 65--78%, renut render sekitar 70%, T4 Render sekitar 55%,
audio `G 821909D0` sekitar 42%.

| No | Isi |
|---|---|
| B1 | Benchmark di satu titik kota yang sama, profil 60 detik, patokan sebelum/sesudah |
| B2 | Audio 40 Hz diukur dampaknya |
| B3 | Bayangan/pantulan diukur dampaknya |
| B4 | Fungsi terpanas di Main XThread ditulis ulang native, satu per satu, dengan verifikasi berdampingan |
| B5 | Kepadatan pejalan kaki/lalu lintas (`t4_density_*`) di-port ke TU8 sebagai pilihan, bawaan 100% |
| B6 | Perbaikan decoder LZX native agar episode bisa memakainya lagi |

**Tidak dilakukan:** menaikkan clock (tetap CPU 1428 / GPU 614 / memori 1600, keputusan pengguna).
Target jujur: menaikkan rata-rata dari sekitar 17--21 mendekati 30 FPS di sebagian besar tempat; 30 FPS
stabil di semua tempat tidak dijamin.

------------------------------------------------------------------------

## 4. Keadaan sekarang

**Source (`C:\BTNX\ultimate`):** hook cek data TU8 (main.cpp), 32 gap, path `update`, **+ gyro**
(`app\src\gta4_gyro.cpp`, CMakeLists baris 227).

**SD (`G:\switch\theft4-ultimate\`):** NRO build v034 (belum ada gyro); gta4.toml seperti 2.1;
rpf asli; `dlc\` 2 paket; `update\` 15 file.

**Belum dipulihkan:** rpf di `C:\BTNX\ultimate\app\assets` (masih patch 1.1). Wajib dipulihkan dari
`C:\BTNX-RPF-ASLI\ASSETS\` (dengan cadangan) **sebelum** build yang menyentuh shader (A4).

------------------------------------------------------------------------

## 5. Langkah berikutnya

1. Terima ~30 baris terakhir output build gyro.
2. Bila berhasil: cadangkan NRO di SD, salin NRO baru, uji gyro dengan `gta4_gyro_log = true`
   (arah sumbu dan tanda), setel lewat toml/menu.
3. Siapkan A3--A7 (analisis alamat TU8 dengan bukti, cek hash shader), gabungkan ke satu patch.
4. Pulihkan rpf `app\assets`, pasang patch Fase A, satu build, uji bermain.
