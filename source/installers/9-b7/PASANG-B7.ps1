# PASANG-B7.ps1 - memasang B7 (pilihan 40 / 30 / 25 % untuk bayangan dan pantulan di menu, batas bawah 20 %) ke source BigTheftNX-4 di PC.
# Hanya satu file yang diganti: app\src\cpu\gta4_tu8_options.cpp. File lama dicadangkan dulu.
# Pakai: powershell -ExecutionPolicy Bypass -File PASANG-B7.ps1
param([string]$Src = 'C:\BTNX\ultimate\app\src\gta4_tu8_options.cpp')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$baru = Join-Path $here 'gta4_tu8_options.cpp'
$HashAsli = '1c16d79fdc4834da19f77f0be6e69402d3ea39966cd90ceefb4052336d1a44b8'  # versi B5, tanpa CR
$HashBaru = '0b8119464998423c9b84e0bb2f40455f5846d8528319174faef06a3fb26df7e2'  # versi B7, tanpa CR

function NormHash([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $n = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $b) { if ($x -ne 13) { $n.Add($x) } }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($sha.ComputeHash($n.ToArray())) -replace '-', '').ToLower()
}

if (-not (Test-Path $Src)) { Write-Host "GAGAL: $Src tidak ada"; exit 1 }
if (-not (Test-Path $baru)) { Write-Host "GAGAL: gta4_tu8_options.cpp baru tidak ada di sebelah skrip ini"; exit 1 }
if ((NormHash $baru) -ne $HashBaru) { Write-Host "GAGAL: file baru di paket rusak"; exit 1 }
$now = NormHash $Src
if ($now -eq $HashBaru) { Write-Host "Sudah terpasang sebelumnya."; Write-Host "PASS"; exit 0 }
if ($now -ne $HashAsli) { Write-Host "GAGAL: source di PC bukan versi yang diharapkan (hash $now); tidak ada yang diubah"; exit 1 }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b7-$stamp"
New-Item -ItemType Directory -Force -Path $bak | Out-Null
Copy-Item $Src (Join-Path $bak 'gta4_tu8_options.cpp')
Write-Host "Cadangan: $bak\gta4_tu8_options.cpp"

# tulis dengan akhir baris CRLF seperti file Windows lain
$teks = [System.IO.File]::ReadAllText($baru) -replace "`r`n", "`n" -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($Src, $teks, (New-Object System.Text.UTF8Encoding($false)))
if ((NormHash $Src) -ne $HashBaru) { Write-Host "GAGAL: hasil tulis tidak sesuai; kembalikan dari $bak"; exit 1 }
Write-Host "gta4_tu8_options.cpp diganti (B7). Tidak perlu direct_calls.py: tidak ada hook atau alamat baru."
Write-Host "PASS"
