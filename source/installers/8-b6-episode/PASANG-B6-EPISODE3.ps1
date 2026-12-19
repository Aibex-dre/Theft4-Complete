# PASANG-B6-EPISODE3.ps1 - perbaikan peluncur episode (B6.2). Belum build.
#   - DLC: alur boot diberi tahu tidak ada save yang dimuat (tidak menunggu save GTA IV). Hook yang sama.
# Mengganti: app\src\gta4_episode_launcher.cpp saja.
# Semua dicek dulu (SHA-256 tanpa beda CRLF/LF); file lama dicadangkan ke C:\BTNX-BACKUP\fase-b6-episode3-<waktu>.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate\app\src'
$here = $PSScriptRoot
$files = @(
  @{ name = 'gta4_episode_launcher.cpp'; old = '23A38AF32A1D48399686CB6495B6AD0F56BC0514300508C473DB44807BABFAD6'; new = 'F080D468214235CD0542C6EA341B5BEAB3C02D579FE8E00B91EF6367F995AC42' }
)
function NormHash([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $t = [Text.Encoding]::UTF8.GetString($b).Replace("`r`n", "`n")
  $sha = [Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($t)))).Replace('-', '')
}
foreach ($f in $files) {
  $src = Join-Path $here $f.name
  $dst = Join-Path $root $f.name
  if (-not (Test-Path $src)) { Write-Host "GAGAL: $($f.name) tidak ada di sebelah skrip"; exit 1 }
  if ((NormHash $src) -ne $f.new) { Write-Host "GAGAL: $($f.name) di paket rusak"; exit 1 }
  if (-not (Test-Path $dst)) { Write-Host "GAGAL: $dst tidak ada (pasang PASANG-B6-EPISODE dan EPISODE2 dulu)"; exit 1 }
  $h = NormHash $dst
  if ($h -eq $f.new) { $f.state = 'sudah' } elseif ($h -eq $f.old) { $f.state = 'ganti' }
  else { Write-Host "GAGAL: $dst bukan versi yang diharapkan (hash $h). Tidak ada yang diubah."; exit 1 }
}
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b6-episode3-$ts"
New-Item -ItemType Directory -Force $bak | Out-Null
foreach ($f in $files) {
  $dst = Join-Path $root $f.name
  if ($f.state -eq 'sudah') { Write-Host "$($f.name): sudah terpasang"; continue }
  Copy-Item $dst (Join-Path $bak $f.name)
  $crlf = [IO.File]::ReadAllText($dst).Contains("`r`n")
  $text = [IO.File]::ReadAllText((Join-Path $here $f.name)).Replace("`r`n", "`n")
  if ($crlf) { $text = $text.Replace("`n", "`r`n") }
  [IO.File]::WriteAllText($dst, $text, (New-Object System.Text.UTF8Encoding($false)))
  if ((NormHash $dst) -ne $f.new) { Write-Host "GAGAL: $($f.name) tidak cocok setelah ditulis; cadangan di $bak"; exit 1 }
  Write-Host "$($f.name): diganti (cadangan di $bak)"
}
Write-Host 'Tidak perlu direct_calls.py: hook-nya sama (sub_82141F00).'
Write-Host 'PASS'
