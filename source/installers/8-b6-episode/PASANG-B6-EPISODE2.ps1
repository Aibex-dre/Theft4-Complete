# PASANG-B6-EPISODE2.ps1 - perbaikan peluncur episode (B6.1). Belum build.
#   - DLC dimulai sebagai episode baru (bukan memuat save GTA IV), hook yang sama (tidak perlu direct_calls).
#   - teks peluncur memakai font sistem Switch, dipanggang di ukurannya sendiri, tebal.
# Mengganti: app\src\gta4_episode_launcher.cpp, app\src\gta4_episode_launcher.h, app\src\renut_app.h.
# Semua dicek dulu (SHA-256 tanpa beda CRLF/LF); file lama dicadangkan ke C:\BTNX-BACKUP\fase-b6-episode2-<waktu>.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate\app\src'
$here = $PSScriptRoot
$files = @(
  @{ name = 'gta4_episode_launcher.cpp'; old = '2DC55CB848F9C7EB43B2B5E627A8099B32AD30C9DD3251EA66DD1050E0E36A6E'; new = '23A38AF32A1D48399686CB6495B6AD0F56BC0514300508C473DB44807BABFAD6' },
  @{ name = 'gta4_episode_launcher.h';   old = '309DCFBDA0273DEF51ABB99A5B3DB9C248173ABDF45203595EC1068F7F3635E7'; new = 'B31CD64EE22DB2178A18E81DC6B7357AA1DFF533A76EF74F137E10309B739DB8' },
  @{ name = 'renut_app.h';               old = '7DD53DA4692171DC88B76C184376D3D2A32C35CC5F003C95DEB3397D9AFF3A03'; new = 'E98D0261096197DD1668B88417722C60B433F1EAF77E4B5850B601B187541E0C' }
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
  if (-not (Test-Path $dst)) { Write-Host "GAGAL: $dst tidak ada (pasang PASANG-B6-EPISODE dulu)"; exit 1 }
  $h = NormHash $dst
  if ($h -eq $f.new) { $f.state = 'sudah' } elseif ($h -eq $f.old) { $f.state = 'ganti' }
  else { Write-Host "GAGAL: $dst bukan versi yang diharapkan (hash $h). Tidak ada yang diubah."; exit 1 }
}
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b6-episode2-$ts"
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
