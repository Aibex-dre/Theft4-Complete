# SALIN-BAGIAN.ps1 - menyalin bagian tertentu xbox360.rpf dari satu versi ke xbox360.rpf di SD.
# Bagian: timecyc (data/timecyc.dat), modifier (tiga data/timecyclemodifiers*.dat), tombol (textures/buttons_360.xtd).
# Dari: asli (C:\BTNX-RPF-ASLI\SD) atau noflicker (C:\BTNX-BACKUP\rpf-sd-sebelum-tes-asli-20261219).
# Daftar isi rpf (TOC) dicek sama dulu; hasil dicek ulang.
# Contoh: powershell -ExecutionPolicy Bypass -File SALIN-BAGIAN.ps1 -Dari noflicker -Bagian timecyc
param(
  [Parameter(Mandatory = $true)][ValidateSet('asli', 'noflicker')][string]$Dari,
  [Parameter(Mandatory = $true)][ValidateSet('timecyc', 'modifier', 'tombol')][string[]]$Bagian,
  [string]$Sd = 'G:\switch\theft4-ultimate\game_root\xbox360.rpf'
)
$ErrorActionPreference = 'Stop'
$src = if ($Dari -eq 'asli') { 'C:\BTNX-RPF-ASLI\SD\xbox360.rpf' } else { 'C:\BTNX-BACKUP\rpf-sd-sebelum-tes-asli-20261219\xbox360.rpf' }
$peta = @{
  timecyc  = @(@{ n = 'data/timecyc.dat'; o = 0x28800; c = 0x2800 })
  modifier = @(@{ n = 'data/timecyclemodifiers.dat'; o = 0x2B000; c = 0x1800 },
               @{ n = 'data/timecyclemodifiers2.dat'; o = 0x2C800; c = 0x0800 },
               @{ n = 'data/timecyclemodifiers3.dat'; o = 0x2D000; c = 0x1000 })
  tombol   = @(@{ n = 'textures/buttons_360.xtd'; o = 0x2E19800; c = 0x3800 })
}
if (-not (Test-Path $src)) { Write-Host "GAGAL: $src tidak ada"; exit 1 }
if (-not (Test-Path $Sd))  { Write-Host "GAGAL: $Sd tidak ada (SD belum terpasang?)"; exit 1 }
$a = [IO.File]::ReadAllBytes($src)
$fs = [IO.File]::Open($Sd, 'Open', 'ReadWrite')
try {
  if ($fs.Length -ne $a.Length) { Write-Host 'GAGAL: ukuran kedua rpf berbeda'; exit 1 }
  $toc = New-Object byte[] (0x7000)
  $fs.Seek(0x800, 'Begin') | Out-Null; [void]$fs.Read($toc, 0, $toc.Length)
  for ($i = 0; $i -lt $toc.Length; $i++) { if ($toc[$i] -ne $a[0x800 + $i]) { Write-Host 'GAGAL: daftar isi rpf berbeda; tidak ada yang diubah'; exit 1 } }
  foreach ($b in $Bagian) {
    foreach ($d in $peta[$b]) {
      $fs.Seek($d.o, 'Begin') | Out-Null; $fs.Write($a, $d.o, $d.c)
      Write-Host "$($d.n): sekarang versi $Dari"
    }
  }
  $fs.Flush()
  foreach ($b in $Bagian) {
    foreach ($d in $peta[$b]) {
      $buf = New-Object byte[] $d.c
      $fs.Seek($d.o, 'Begin') | Out-Null; [void]$fs.Read($buf, 0, $d.c)
      for ($i = 0; $i -lt $d.c; $i++) { if ($buf[$i] -ne $a[$d.o + $i]) { Write-Host "GAGAL: cek ulang $($d.n) tidak cocok"; exit 1 } }
    }
  }
} finally { $fs.Close() }
Write-Host 'PASS'
