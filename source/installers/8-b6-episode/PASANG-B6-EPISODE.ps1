# PASANG-B6-EPISODE.ps1 - memasang peluncur episode (GTA IV / TLAD / TBoGT) ke source BigTheftNX-4 di PC. Belum build.
#   1. app\src\gta4_episode_launcher.cpp dan .h   (baru)
#   2. app\src\renut_app.h                        (diganti: +1 include, +1 panggilan RegisterEpisodeLauncher)
#   3. app\CMakeLists.txt                         (+1 baris di bawah src/shader_prep_screen.cpp)
#   4. tools\direct_calls.py --redo               (hook baru: sub_82141F00)
# Semua dicek dulu (SHA-256 tanpa beda CRLF/LF); file lama dicadangkan ke C:\BTNX-BACKUP\fase-b6-episode-<waktu>.
# Pakai: powershell -ExecutionPolicy Bypass -File PASANG-B6-EPISODE.ps1
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$py = 'C:\Program Files\Python313\python.exe'
$here = $PSScriptRoot
$AppOld = 'CE30055D0B48BCE7D5227B43C5C203DF667E932DB3A78934A0063BC7E961AC19'
$AppNew = '7DD53DA4692171DC88B76C184376D3D2A32C35CC5F003C95DEB3397D9AFF3A03'
$CppNew = '2DC55CB848F9C7EB43B2B5E627A8099B32AD30C9DD3251EA66DD1050E0E36A6E'
$HNew   = '309DCFBDA0273DEF51ABB99A5B3DB9C248173ABDF45203595EC1068F7F3635E7'
$CmLine = '    src/gta4_episode_launcher.cpp  # theft4-tu8 (2026-12-19, B6): the episode launcher (GTA IV / TLAD / TBoGT)'

function NormHash([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $t = [Text.Encoding]::UTF8.GetString($b).Replace("`r`n", "`n")
  $sha = [Security.Cryptography.SHA256]::Create()
  return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($t)))).Replace('-', '')
}
function Gagal([string]$m) { Write-Host "GAGAL: $m"; exit 1 }

$app = Join-Path $root 'app\src\renut_app.h'
$cpp = Join-Path $root 'app\src\gta4_episode_launcher.cpp'
$hh  = Join-Path $root 'app\src\gta4_episode_launcher.h'
$cml = Join-Path $root 'app\CMakeLists.txt'

# --- periksa semua dulu ---
foreach ($n in 'renut_app.h', 'gta4_episode_launcher.cpp', 'gta4_episode_launcher.h') {
  if (-not (Test-Path (Join-Path $here $n))) { Gagal "$n tidak ada di sebelah skrip ini" }
}
if ((NormHash (Join-Path $here 'renut_app.h')) -ne $AppNew) { Gagal 'renut_app.h di paket rusak' }
if ((NormHash (Join-Path $here 'gta4_episode_launcher.cpp')) -ne $CppNew) { Gagal 'gta4_episode_launcher.cpp di paket rusak' }
if ((NormHash (Join-Path $here 'gta4_episode_launcher.h')) -ne $HNew) { Gagal 'gta4_episode_launcher.h di paket rusak' }
foreach ($p in $app, $cml) { if (-not (Test-Path $p)) { Gagal "$p tidak ada" } }
$appNow = NormHash $app
if ($appNow -ne $AppOld -and $appNow -ne $AppNew) { Gagal "renut_app.h di PC bukan versi yang diharapkan (hash $appNow). Tidak ada yang diubah." }
foreach ($p in @(@($cpp, $CppNew), @($hh, $HNew))) {
  if ((Test-Path $p[0]) -and (NormHash $p[0]) -ne $p[1]) { Gagal "$($p[0]) sudah ada dengan isi lain. Tidak ada yang diubah." }
}
$cmlText = [IO.File]::ReadAllText($cml)
$cmlHas = $cmlText.Contains('src/gta4_episode_launcher.cpp')
if (-not $cmlHas) {
  $anchor = ([regex]::Matches($cmlText, '(?m)^\s*src/shader_prep_screen\.cpp')).Count
  if ($anchor -ne 1) { Gagal "baris src/shader_prep_screen.cpp di CMakeLists ditemukan $anchor kali" }
}
$other = Get-ChildItem (Join-Path $root 'app\src') -Recurse -Include *.cpp, *.h |
  Where-Object { $_.FullName -ne $cpp } | Select-String -SimpleMatch 'REX_HOOK_RAW(sub_82141F00)'
if ($other) { Gagal "sub_82141F00 sudah di-hook di $($other[0].Path). Tidak ada yang diubah." }
if (-not (Test-Path $py)) { Gagal "python tidak ada di $py" }

# --- cadangan ---
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-b6-episode-$ts"
New-Item -ItemType Directory -Force $bak | Out-Null
Copy-Item $app (Join-Path $bak 'renut_app.h')
Copy-Item $cml (Join-Path $bak 'CMakeLists.txt')
Write-Host "Cadangan: $bak"

# --- tulis ---
function TulisSeperti([string]$src, [string]$dst, [bool]$crlf) {
  $t = [IO.File]::ReadAllText($src).Replace("`r`n", "`n")
  if ($crlf) { $t = $t.Replace("`n", "`r`n") }
  [IO.File]::WriteAllText($dst, $t, (New-Object System.Text.UTF8Encoding($false)))
}
$appCrlf = [IO.File]::ReadAllText($app).Contains("`r`n")
if ($appNow -ne $AppNew) { TulisSeperti (Join-Path $here 'renut_app.h') $app $appCrlf; Write-Host 'renut_app.h: diganti' }
else { Write-Host 'renut_app.h: sudah terpasang' }
TulisSeperti (Join-Path $here 'gta4_episode_launcher.cpp') $cpp $appCrlf
TulisSeperti (Join-Path $here 'gta4_episode_launcher.h') $hh $appCrlf
Write-Host 'gta4_episode_launcher.cpp / .h: ditulis'
if (-not $cmlHas) {
  $raw = [IO.File]::ReadAllBytes($cml)
  $bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
  $nl = if ($cmlText.Contains("`r`n")) { "`r`n" } else { "`n" }
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($l in ($cmlText -split "`r?`n", -1)) {
    $out.Add($l)
    if ($l.Trim().StartsWith('src/shader_prep_screen.cpp')) { $out.Add($CmLine) }
  }
  [IO.File]::WriteAllText($cml, ($out -join $nl), (New-Object System.Text.UTF8Encoding($bom)))
  Write-Host 'CMakeLists.txt: 1 baris ditambah'
} else { Write-Host 'CMakeLists.txt: sudah berisi peluncur' }

# --- periksa hasil ---
if ((NormHash $app) -ne $AppNew) { Gagal "renut_app.h tidak cocok setelah ditulis; kembalikan dari $bak" }
if ((NormHash $cpp) -ne $CppNew -or (NormHash $hh) -ne $HNew) { Gagal "file peluncur tidak cocok setelah ditulis" }

# --- direct_calls ---
Push-Location $root
try { & $py tools\direct_calls.py --redo; $code = $LASTEXITCODE } finally { Pop-Location }
if ($code -ne 0) { Gagal "direct_calls.py keluar dengan kode $code (source sudah diubah; cadangan di $bak)" }

Select-String -Path $cml -SimpleMatch 'gta4_episode_launcher' | ForEach-Object { Write-Host "CMakeLists baris $($_.LineNumber): $($_.Line.Trim())" }
Select-String -Path $app -SimpleMatch 'EpisodeLauncher' | ForEach-Object { Write-Host "renut_app.h baris $($_.LineNumber): $($_.Line.Trim())" }
Write-Host 'PASS'
