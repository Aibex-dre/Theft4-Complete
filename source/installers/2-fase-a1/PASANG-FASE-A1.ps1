# PASANG-FASE-A1.ps1 - Fase A bagian 1: audio +5 dB untuk semua frame (A3) dan pilihan LOD bayangan/pantulan (A5).
# Mengubah: sdk\src\audio\downmix.cpp, app\src\gta4_gyro.cpp (diganti), app\CMakeLists.txt (+1 baris),
#           app\src\gta4_tu8_options.cpp (baru); lalu menjalankan tools\direct_calls.py --redo.
# Semua file dicadangkan dulu ke C:\BTNX-BACKUP\fase-a1-<waktu>\. Tidak menyentuh generated selain --redo.
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$py   = 'C:\Program Files\Python313\python.exe'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$dm   = Join-Path $root 'sdk\src\audio\downmix.cpp'
$cml  = Join-Path $root 'app\CMakeLists.txt'
$gyro = Join-Path $root 'app\src\gta4_gyro.cpp'
$opt  = Join-Path $root 'app\src\gta4_tu8_options.cpp'
function Stop-Gagal($m) { Write-Host "GAGAL: $m"; Write-Host 'Tidak ada file yang diubah.'; exit 1 }

foreach ($f in @($dm, $cml, $gyro, (Join-Path $here 'gta4_gyro.cpp'), (Join-Path $here 'gta4_tu8_options.cpp'), $py)) {
  if (-not (Test-Path $f)) { Stop-Gagal "$f tidak ada" }
}
if (Test-Path $opt) { Stop-Gagal "$opt sudah ada (fase A1 sudah pernah dipasang?)" }

# --- periksa titik ubah sebelum menulis apa pun ---
$dmText = [IO.File]::ReadAllText($dm)
$retOld = '  return (any & 0xFFFFFF7Fu) ? 1.0f : gain;'
$anchor = '    .lifecycle(rex::cvar::Lifecycle::kInitOnly);' + "`n" + "`n" + 'namespace rex::audio {'
$dmNl = if ($dmText.Contains("`r`n")) { "`r`n" } else { "`n" }
$anchorN = $anchor.Replace("`n", $dmNl)
if (([regex]::Matches($dmText, [regex]::Escape($retOld))).Count -ne 1) { Stop-Gagal 'baris return StereoFrameGain tidak ditemukan tepat 1 kali' }
if (([regex]::Matches($dmText, [regex]::Escape($anchorN))).Count -ne 1) { Stop-Gagal 'titik sisip cvar di downmix.cpp tidak ditemukan tepat 1 kali' }
if ($dmText.Contains('audio_stereo_frame_gain_all')) { Stop-Gagal 'downmix.cpp sudah berisi audio_stereo_frame_gain_all' }
$cmlText = [IO.File]::ReadAllText($cml)
if (-not $cmlText.Contains('src/gta4_gyro.cpp')) { Stop-Gagal 'CMakeLists belum berisi gta4_gyro.cpp (pasang patch gyro dulu)' }
if ($cmlText.Contains('src/gta4_tu8_options.cpp')) { Stop-Gagal 'CMakeLists sudah berisi gta4_tu8_options.cpp' }

# --- cadangan ---
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-a1-$ts"
New-Item -ItemType Directory -Force $bak | Out-Null
Copy-Item $dm, $cml, $gyro $bak
Write-Host "Cadangan: $bak"

# --- downmix.cpp (A3) ---
$cvar = $dmNl + 'REXCVAR_DEFINE_BOOL(audio_stereo_frame_gain_all, false, "Audio",' + $dmNl +
        '                    "theft4-tu8 (NoFlicker 1.1): audio_stereo_frame_gain on every frame, not only on stereo ones")' + $dmNl +
        '    .lifecycle(rex::cvar::Lifecycle::kInitOnly);'
$dmText = $dmText.Replace($anchorN, $anchorN.Replace('kInitOnly);', 'kInitOnly);' + $cvar))
$retNew = '  static const bool all_frames = REXCVAR_GET(audio_stereo_frame_gain_all);  // theft4-tu8 (NoFlicker 1.1)' + $dmNl +
          '  return ((any & 0xFFFFFF7Fu) && !all_frames) ? 1.0f : gain;'
$dmText = $dmText.Replace($retOld, $retNew)
$bom = [IO.File]::ReadAllBytes($dm)
$hasBom = ($bom.Length -ge 3 -and $bom[0] -eq 0xEF -and $bom[1] -eq 0xBB -and $bom[2] -eq 0xBF)
[IO.File]::WriteAllText($dm, $dmText, (New-Object System.Text.UTF8Encoding($hasBom)))

# --- gyro (diganti) + options (baru) + CMakeLists ---
Copy-Item (Join-Path $here 'gta4_gyro.cpp') $gyro -Force
Copy-Item (Join-Path $here 'gta4_tu8_options.cpp') $opt
$raw = [IO.File]::ReadAllBytes($cml)
$cbom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
$nl = if ($cmlText.Contains("`r`n")) { "`r`n" } else { "`n" }
$lines = $cmlText -split "`r?`n", -1
$out = New-Object System.Collections.Generic.List[string]
$added = 0
foreach ($l in $lines) {
  $out.Add($l)
  if ($l.Trim().StartsWith('src/gta4_gyro.cpp')) { $out.Add('    src/gta4_tu8_options.cpp  # theft4-tu8 (2026-12-14): LOD options (Phase A5)'); $added++ }
}
if ($added -ne 1) { Copy-Item (Join-Path $bak 'CMakeLists.txt') $cml -Force; Stop-Gagal "baris gyro di CMakeLists ditemukan $added kali" }
[IO.File]::WriteAllText($cml, ($out -join $nl), (New-Object System.Text.UTF8Encoding($cbom)))

# --- direct_calls --redo (hook baru: sub_825245A8, sub_82520BE0) ---
Push-Location $root
& $py tools\direct_calls.py --redo
$rc = $LASTEXITCODE
Pop-Location
if ($rc -ne 0) { Write-Host "GAGAL: direct_calls.py --redo keluar dengan kode $rc (file sumber sudah diubah; cadangan di $bak)"; exit 1 }

Write-Host '--- periksa ---'
Select-String -Path $dm -SimpleMatch 'audio_stereo_frame_gain_all' | ForEach-Object { Write-Host "downmix baris $($_.LineNumber): $($_.Line.Trim())" }
Select-String -Path $cml -SimpleMatch 'src/gta4_' | ForEach-Object { Write-Host "CMakeLists baris $($_.LineNumber): $($_.Line.Trim())" }
Select-String -Path $gyro -SimpleMatch 'AddOptionRows(rows)' | ForEach-Object { Write-Host "gyro baris $($_.LineNumber): $($_.Line.Trim())" }
Write-Host "options: $((Get-Item $opt).Length) byte"
Write-Host 'PASS'
