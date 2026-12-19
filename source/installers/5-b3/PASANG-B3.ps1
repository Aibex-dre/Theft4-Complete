# PASANG-B3.ps1 - satu paket sebelum build:
#   1. app\src\gta4_tu8_options.cpp  : hook audio 40 Hz (sub_82902420) + baris menu "Audio engine rate"  (Fase B2)
#   2. app\src\cpu\gta4_threads_rules.h : alamat TU8 untuk mixer (821909D0), RAGE Audio (82902728), streamer (8284C5E8)
#   3. tools\direct_calls.py --redo
#   4. menampilkan kunci t4_* / gta4_xaudio_* yang ada di gta4.toml (hanya dibaca)
# Tiap file lama dicek isinya (SHA-256, tanpa beda CRLF/LF) dan dicadangkan dulu. Belum build.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$py = 'C:\Program Files\Python313\python.exe'
$toml = 'G:\switch\theft4-ultimate\gta4.toml'
$files = @(
  @{ name = 'gta4_tu8_options.cpp'; dst = 'app\src\gta4_tu8_options.cpp';
     old = 'AD2AFE590CCEBD179C3AE1F1B8DB4D84E823C48498DFBA5C20A237BC2EB72A24';
     new = '86110C4A59CCC4AA3F57E97A20660C669579955C39BA6605961F1A73D14D0D5E' },
  @{ name = 'gta4_threads_rules.h'; dst = 'app\src\cpu\gta4_threads_rules.h';
     old = '0DFCBD0E7A487FF54A4FBAE894A29D3DAAFA5A437D369C22C49BD36E7431907A';
     new = 'B95E32189D353A4228EC092EFD26774C287AD9369350C753780F8D86CFD2E3A8' }
)
function NormHash([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $t = [Text.Encoding]::UTF8.GetString($b).Replace("`r`n", "`n")
  $sha = [Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($t)))).Replace('-', '')
}
# periksa semua dulu, baru ubah
foreach ($f in $files) {
  $src = Join-Path $PSScriptRoot $f.name
  $dst = Join-Path $root $f.dst
  if (-not (Test-Path $src)) { Write-Host "GAGAL: $src tidak ada"; exit 1 }
  if ((NormHash $src) -ne $f.new) { Write-Host "GAGAL: $($f.name) di paket rusak (hash)"; exit 1 }
  if (-not (Test-Path $dst)) { Write-Host "GAGAL: $dst tidak ada"; exit 1 }
  $h = NormHash $dst
  if ($h -eq $f.new) { $f.state = 'sudah' }
  elseif ($h -eq $f.old) { $f.state = 'ganti' }
  else { Write-Host "GAGAL: $dst bukan versi yang diharapkan (hash $h). Tidak ada yang diubah."; exit 1 }
}
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b3-$ts"
New-Item -ItemType Directory -Force $bak | Out-Null
foreach ($f in $files) {
  $dst = Join-Path $root $f.dst
  if ($f.state -eq 'sudah') { Write-Host "$($f.dst): sudah terpasang"; continue }
  Copy-Item $dst (Join-Path $bak $f.name)
  $orig = [IO.File]::ReadAllText($dst)
  $text = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $f.name)).Replace("`r`n", "`n")
  if ($orig.Contains("`r`n")) { $text = $text.Replace("`n", "`r`n") }
  [IO.File]::WriteAllText($dst, $text, (New-Object System.Text.UTF8Encoding($false)))
  if ((NormHash $dst) -ne $f.new) { Write-Host "GAGAL: $($f.dst) tidak cocok setelah ditulis; cadangan di $bak"; exit 1 }
  Write-Host "$($f.dst): diganti (cadangan di $bak)"
}
if (-not (Test-Path $py)) { Write-Host "GAGAL: python tidak ada di $py"; exit 1 }
Push-Location $root
try { & $py tools\direct_calls.py --redo; $code = $LASTEXITCODE } finally { Pop-Location }
if ($code -ne 0) { Write-Host "GAGAL: direct_calls.py keluar dengan kode $code"; exit 1 }
Write-Host '--- kunci thread di gta4.toml (dibaca saja) ---'
if (Test-Path $toml) {
  Select-String -Path $toml -Pattern '^\s*(t4_core_|t4_prio_|gta4_xaudio_|gta4_audio_engine_hz)' |
    ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line)" }
} else { Write-Host "(SD tidak terpasang: $toml tidak terbaca)" }
Write-Host 'PASS'
