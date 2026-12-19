# PASANG-B4A.ps1 - memasang perbaikan B4a (native LZX) ke source BigTheftNX-4 di PC.
# Hanya satu file yang diganti: app\src\cpu\gta4_lzx_native.cpp. File lama dicadangkan dulu.
# Pakai: powershell -ExecutionPolicy Bypass -File PASANG-B4A.ps1
param([string]$Src = 'C:\BTNX\ultimate\app\src\cpu\gta4_lzx_native.cpp')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$baru = Join-Path $here 'gta4_lzx_native.cpp'
$HashAsli = 'c5d442f941c3b0fe0bd473430dbf8fcd479c5ac9569d1d69bb63365c52f5e84e'  # versi lama, tanpa CR
$HashBaru = '1caed213ac35444cdc6f9459a47a9124a7ade1962775be6e5511dbd5cca59801'  # versi B4a, tanpa CR

function NormHash([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $n = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $b) { if ($x -ne 13) { $n.Add($x) } }
  $sha = [System.Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($sha.ComputeHash($n.ToArray())) -replace '-', '').ToLower()
}

if (-not (Test-Path $Src)) { Write-Host "GAGAL: $Src tidak ada"; exit 1 }
if (-not (Test-Path $baru)) { Write-Host "GAGAL: gta4_lzx_native.cpp baru tidak ada di sebelah skrip ini"; exit 1 }
if ((NormHash $baru) -ne $HashBaru) { Write-Host "GAGAL: file baru di paket rusak"; exit 1 }
$now = NormHash $Src
if ($now -eq $HashBaru) { Write-Host "Sudah terpasang sebelumnya."; Write-Host "PASS"; exit 0 }
if ($now -ne $HashAsli) { Write-Host "GAGAL: source di PC bukan versi yang diharapkan (hash $now); tidak ada yang diubah"; exit 1 }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b4a-$stamp"
New-Item -ItemType Directory -Force -Path $bak | Out-Null
Copy-Item $Src (Join-Path $bak 'gta4_lzx_native.cpp')
Write-Host "Cadangan: $bak\gta4_lzx_native.cpp"

# tulis dengan akhir baris CRLF seperti file Windows lain
$teks = [System.IO.File]::ReadAllText($baru) -replace "`r`n", "`n" -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($Src, $teks, (New-Object System.Text.UTF8Encoding($false)))
if ((NormHash $Src) -ne $HashBaru) { Write-Host "GAGAL: hasil tulis tidak sesuai; kembalikan dari $bak"; exit 1 }
Write-Host "gta4_lzx_native.cpp diganti (B4a). Tidak perlu direct_calls.py: tidak ada hook atau alamat baru."
Write-Host "PASS"
