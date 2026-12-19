# TOMBOL-ASLI.ps1 - di xbox360.rpf SD (versi NoFlicker 1.1), kembalikan HANYA textures/buttons_360.xtd
# (gambar tombol) ke versi asli game. Tes 19 Des 2026: dengan xtd tombol dari NoFlicker, cutscene dalam ruangan
# menjadi gelap; dengan xtd asli, normal (ikon Switch tetap dipasang oleh port lewat switch_icons.bin).
# timecyc, modifier dan perbaikan NoFlicker lain tidak disentuh. Daftar isi rpf (TOC) dicek sama dulu.
# Pakai: powershell -ExecutionPolicy Bypass -File TOMBOL-ASLI.ps1
param(
  [string]$Asli = 'C:\BTNX-RPF-ASLI\SD\xbox360.rpf',
  [string]$Sd   = 'G:\switch\theft4-ultimate\game_root\xbox360.rpf'
)
$ErrorActionPreference = 'Stop'
# slot data buttons_360.xtd: 0x2E19800 sampai file berikutnya (cashmachine.xtd) di 0x2E1D000
$daerah = @(
  @{ n = 'textures/buttons_360.xtd'; o = 0x2E19800; c = 0x3800 }
)
if (-not (Test-Path $Asli)) { Write-Host "GAGAL: $Asli tidak ada"; exit 1 }
if (-not (Test-Path $Sd))   { Write-Host "GAGAL: $Sd tidak ada (SD belum terpasang?)"; exit 1 }
$a = [IO.File]::ReadAllBytes($Asli)
$fs = [IO.File]::Open($Sd, 'Open', 'ReadWrite')
try {
  if ($fs.Length -ne $a.Length) { Write-Host "GAGAL: ukuran kedua rpf berbeda"; exit 1 }
  # TOC (0x800 .. 0x7800, 28672 byte menurut kepala rpf) harus sama persis, kalau tidak, jangan ubah apa pun
  $toc = New-Object byte[] (0x7000)
  $fs.Seek(0x800, 'Begin') | Out-Null; [void]$fs.Read($toc, 0, $toc.Length)
  for ($i = 0; $i -lt $toc.Length; $i++) { if ($toc[$i] -ne $a[0x800 + $i]) { Write-Host "GAGAL: daftar isi rpf SD berbeda dari asli; tidak ada yang diubah"; exit 1 } }
  foreach ($d in $daerah) {
    $buf = New-Object byte[] $d.c
    $fs.Seek($d.o, 'Begin') | Out-Null; [void]$fs.Read($buf, 0, $d.c)
    $sama = $true
    for ($i = 0; $i -lt $d.c; $i++) { if ($buf[$i] -ne $a[$d.o + $i]) { $sama = $false; break } }
    if ($sama) { Write-Host "$($d.n): sudah asli"; continue }
    $fs.Seek($d.o, 'Begin') | Out-Null; $fs.Write($a, $d.o, $d.c)
    Write-Host "$($d.n): dikembalikan ke asli"
  }
  $fs.Flush()
  foreach ($d in $daerah) {
    $buf = New-Object byte[] $d.c
    $fs.Seek($d.o, 'Begin') | Out-Null; [void]$fs.Read($buf, 0, $d.c)
    for ($i = 0; $i -lt $d.c; $i++) { if ($buf[$i] -ne $a[$d.o + $i]) { Write-Host "GAGAL: cek ulang $($d.n) tidak cocok"; exit 1 } }
  }
} finally { $fs.Close() }
Write-Host 'PASS'
