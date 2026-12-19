# MODIFIER-ASLI.ps1 - di xbox360.rpf SD (versi NoFlicker 1.1), kembalikan HANYA tiga file
# timecyclemodifiers*.dat (pengaturan cahaya ruangan dalam/cutscene) ke versi asli game.
# timecyc.dat dan file NoFlicker lainnya tidak disentuh. Daftar isi rpf (TOC) sama di kedua versi,
# jadi cukup menyalin daerah data mentah tiap file pada posisi yang sama.
# Pakai: powershell -ExecutionPolicy Bypass -File MODIFIER-ASLI.ps1 [-Timecyc]
param(
  [switch]$Timecyc,
  [string]$Asli = 'C:\BTNX-RPF-ASLI\SD\xbox360.rpf',
  [string]$Sd   = 'G:\switch\theft4-ultimate\game_root\xbox360.rpf'
)
$ErrorActionPreference = 'Stop'
# posisi data dan ukuran terkompresi dari TOC (sama di asli dan NoFlicker 1.1)
$daerah = @(
  @{ n = 'data/timecyclemodifiers.dat';  o = 0x2B000; c = 0x1689 },
  @{ n = 'data/timecyclemodifiers2.dat'; o = 0x2C800; c = 0x06DE },
  @{ n = 'data/timecyclemodifiers3.dat'; o = 0x2D000; c = 0x0E98 }
)
# -Timecyc: timecyc.dat (cahaya luar ruangan per jam/cuaca) juga dikembalikan ke asli
if ($Timecyc) { $daerah += @{ n = 'data/timecyc.dat'; o = 0x28800; c = 0x253C } }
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
