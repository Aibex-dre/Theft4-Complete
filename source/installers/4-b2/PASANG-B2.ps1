# PASANG-B2.ps1 - Fase B2 (audio 40 Hz): mengganti app\src\gta4_tu8_options.cpp dengan versi yang punya
# hook sub_82902420 + baris menu "Audio engine rate", lalu menjalankan tools\direct_calls.py --redo.
# Hanya jalan kalau file lama sama persis dengan versi Fase A (dicek SHA-256). Selalu dicadangkan dulu.
# Belum build. Letakkan gta4_tu8_options.cpp (dari paket ini) di folder yang sama dengan script ini.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$dst = Join-Path $root 'app\src\gta4_tu8_options.cpp'
$src = Join-Path $PSScriptRoot 'gta4_tu8_options.cpp'
$oldHash = 'AD2AFE590CCEBD179C3AE1F1B8DB4D84E823C48498DFBA5C20A237BC2EB72A24'
$newHash = '86110C4A59CCC4AA3F57E97A20660C669579955C39BA6605961F1A73D14D0D5E'
$py = 'C:\Program Files\Python313\python.exe'

if (-not (Test-Path $src)) { Write-Host "GAGAL: $src tidak ada (taruh gta4_tu8_options.cpp di samping script)"; exit 1 }
if ((Get-FileHash $src -Algorithm SHA256).Hash -ne $newHash) { Write-Host 'GAGAL: file baru rusak/beda (hash)'; exit 1 }
if (-not (Test-Path $dst)) { Write-Host "GAGAL: $dst tidak ada"; exit 1 }
$cur = (Get-FileHash $dst -Algorithm SHA256).Hash
if ($cur -eq $newHash) { Write-Host 'Sudah terpasang sebelumnya (hash sama), lanjut ke direct_calls.' }
elseif ($cur -ne $oldHash) { Write-Host "GAGAL: $dst bukan versi Fase A (hash $cur). Tidak diubah."; exit 1 }
else {
  $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
  $bak = "C:\BTNX-BACKUP\fase-b2-$ts"
  New-Item -ItemType Directory -Force $bak | Out-Null
  Copy-Item $dst (Join-Path $bak 'gta4_tu8_options.cpp')
  Write-Host "Cadangan: $bak"
  Copy-Item $src $dst -Force
  if ((Get-FileHash $dst -Algorithm SHA256).Hash -ne $newHash) { Write-Host 'GAGAL: salin tidak cocok'; exit 1 }
  Write-Host 'gta4_tu8_options.cpp diganti (hash cocok).'
}
if (-not (Test-Path $py)) { Write-Host "GAGAL: python tidak ada di $py"; exit 1 }
Push-Location $root
try {
  & $py tools\direct_calls.py --redo
  $code = $LASTEXITCODE
} finally { Pop-Location }
if ($code -ne 0) { Write-Host "GAGAL: direct_calls.py keluar dengan kode $code"; exit 1 }
Write-Host 'PASS'
