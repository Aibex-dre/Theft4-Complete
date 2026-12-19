# PASANG-GYRO.ps1 - memasang fitur gyro (gta4_gyro.cpp) ke source C:\BTNX\ultimate
# Hanya menambah 1 file baru dan 1 baris di app\CMakeLists.txt (dicadangkan dulu). Tidak mengubah generated.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $here 'gta4_gyro.cpp'
$cml  = Join-Path $root 'app\CMakeLists.txt'
$xam  = Join-Path $root 'sdk\src\kernel\xam\xam_input.cpp'
$menu = Join-Path $root 'app\src\game_menu.h'
$dst  = Join-Path $root 'app\src\gta4_gyro.cpp'
$bak  = 'C:\BTNX-BACKUP'

function Stop-Gagal($m) { Write-Host "GAGAL: $m"; Write-Host 'Tidak ada file yang diubah.'; exit 1 }

if (-not (Test-Path $src))  { Stop-Gagal "gta4_gyro.cpp tidak ada di $here" }
if (-not (Test-Path $cml))  { Stop-Gagal "$cml tidak ada" }
if (-not (Test-Path $xam))  { Stop-Gagal "$xam tidak ada" }
if (Test-Path $dst)         { Stop-Gagal "$dst sudah ada (gyro sudah pernah dipasang?)" }
if (-not (Select-String -Path $xam -SimpleMatch -Quiet 'void (*g_after_input_state)(uint32_t user, void* state)')) { Stop-Gagal 'g_after_input_state tidak ditemukan di xam_input.cpp' }
if (-not (Select-String -Path $menu -SimpleMatch -Quiet 'void SetGameMenuRows(GameMenuRowsHook hook);')) { Stop-Gagal 'SetGameMenuRows tidak ditemukan di game_menu.h' }
$lain = Get-ChildItem (Join-Path $root 'app\src') -Recurse -Include *.cpp,*.h | Select-String -SimpleMatch 'SetGameMenuRows(&'
if ($lain) { Stop-Gagal "SetGameMenuRows sudah dipakai di: $($lain[0].Path)" }

$raw = [IO.File]::ReadAllBytes($cml)
$bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
$text = [IO.File]::ReadAllText($cml)
$nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$lines = $text -split "`r?`n", -1
$idx = @(); for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim().StartsWith('src/gamer_picture.cpp')) { $idx += $i } }
if ($idx.Count -ne 1) { Stop-Gagal "baris src/gamer_picture.cpp ditemukan $($idx.Count) kali (harus 1)" }
if ($text.Contains('src/gta4_gyro.cpp')) { Stop-Gagal 'CMakeLists.txt sudah berisi gta4_gyro.cpp' }

New-Item -ItemType Directory -Force $bak | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bakfile = Join-Path $bak "CMakeLists.txt.sebelum-gyro-$ts"
Copy-Item $cml $bakfile
$before = (Get-FileHash $cml -Algorithm SHA256).Hash

$new = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $lines.Count; $i++) {
  $new.Add($lines[$i])
  if ($i -eq $idx[0]) { $new.Add('    src/gta4_gyro.cpp  # theft4-tu8 (2026-12-13): gyro aiming (Settings: Gyro aiming / sensitivity / invert)') }
}
[IO.File]::WriteAllText($cml, ($new -join $nl), (New-Object System.Text.UTF8Encoding($bom)))
Copy-Item $src $dst

$after = (Get-FileHash $cml -Algorithm SHA256).Hash
Write-Host "Cadangan CMakeLists : $bakfile"
Write-Host "CMakeLists SHA-256  : $before -> $after"
Write-Host "File baru           : $dst  ($((Get-Item $dst).Length) byte)"
Select-String -Path $cml -SimpleMatch 'gta4_gyro.cpp' | ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line.Trim())" }
Write-Host 'PASS'
