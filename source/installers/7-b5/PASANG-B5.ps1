# PASANG-B5.ps1 - memasang perbaikan B5 (pilihan Off untuk bayangan dan pantulan di menu) ke source BigTheftNX-4 di PC.
# Hanya satu file yang diganti: app\src\cpu\gta4_tu8_options.cpp. File lama dicadangkan dulu.
# Pakai: powershell -ExecutionPolicy Bypass -File PASANG-B5.ps1
param([string]$Src = 'C:\BTNX\ultimate\app\src\gta4_tu8_options.cpp')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$baru = Join-Path $here 'gta4_tu8_options.cpp'
$HashAsli = '86110c4a59ccc4aa3f57e97a20660c669579955c39ba6605961f1a73d14d0d5e'  # versi lama, tanpa CR
$HashBaru = '1c16d79fdc4834da19f77f0be6e69402d3ea39966cd90ceefb4052336d1a44b8'  # versi B5, tanpa CR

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
if ($now -ne $HashAsli -and $now -ne '63c44bbee16e6ead8f809c0486a0d7d71e879de4481bf2a311f80eff4ebe3c85') { Write-Host "GAGAL: source di PC bukan versi yang diharapkan (hash $now); tidak ada yang diubah"; exit 1 }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b5-$stamp"
New-Item -ItemType Directory -Force -Path $bak | Out-Null
Copy-Item $Src (Join-Path $bak 'gta4_tu8_options.cpp')
Write-Host "Cadangan: $bak\gta4_tu8_options.cpp"

# tulis dengan akhir baris CRLF seperti file Windows lain
$teks = [System.IO.File]::ReadAllText($baru) -replace "`r`n", "`n" -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($Src, $teks, (New-Object System.Text.UTF8Encoding($false)))
if ((NormHash $Src) -ne $HashBaru) { Write-Host "GAGAL: hasil tulis tidak sesuai; kembalikan dari $bak"; exit 1 }
Write-Host "gta4_tu8_options.cpp diganti (B5). Tidak perlu direct_calls.py: tidak ada hook atau alamat baru."
Write-Host "PASS"
