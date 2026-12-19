# PASANG-FASE-A2.ps1 - Fase A bagian 2: ikon tombol Switch tanpa mengubah rpf (A6).
# Mengubah: sdk\src\system\xfile.cpp (titik sambung baca file), app\CMakeLists.txt (+1 baris),
#           app\src\gta4_switch_icons.cpp (baru). Semua dicadangkan dulu ke C:\BTNX-BACKUP\fase-a2-<waktu>\.
# switch_icons.bin TIDAK disalin oleh skrip ini (itu untuk SD, langkah terpisah).
$ErrorActionPreference = 'Stop'
$root = 'C:\BTNX\ultimate'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$xf   = Join-Path $root 'sdk\src\system\xfile.cpp'
$cml  = Join-Path $root 'app\CMakeLists.txt'
$icon = Join-Path $root 'app\src\gta4_switch_icons.cpp'
function Stop-Gagal($m) { Write-Host "GAGAL: $m"; Write-Host 'Tidak ada file yang diubah.'; exit 1 }

foreach ($f in @($xf, $cml, (Join-Path $here 'gta4_switch_icons.cpp'))) { if (-not (Test-Path $f)) { Stop-Gagal "$f tidak ada" } }
if (Test-Path $icon) { Stop-Gagal "$icon sudah ada (fase A2 sudah pernah dipasang?)" }

$xt = [IO.File]::ReadAllText($xf)
$nl = if ($xt.Contains("`r`n")) { "`r`n" } else { "`n" }
if ($xt.Contains('g_xfile_read_overlay')) { Stop-Gagal 'xfile.cpp sudah berisi g_xfile_read_overlay' }
$lines = [System.Collections.Generic.List[string]]($xt -split "`r?`n", -1)
$ns = @(); $ok = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -ceq 'namespace rex::system {') { $ns += $i }
  if ($lines[$i] -ceq '          if (XSUCCEEDED(result)) {') { $ok += $i }
}
if ($ns.Count -ne 1) { Stop-Gagal "baris 'namespace rex::system {' ditemukan $($ns.Count) kali (harus 1)" }
if ($ok.Count -ne 1) { Stop-Gagal "baris 'if (XSUCCEEDED(result)) {' (10 spasi) ditemukan $($ok.Count) kali (harus 1)" }
if (-not $lines[$ok[0] - 8].Contains('file_->ReadSync(')) { Stop-Gagal 'titik sisip bukan sesudah file_->ReadSync(...)' }

$cmlText = [IO.File]::ReadAllText($cml)
if (-not $cmlText.Contains('src/gta4_tu8_options.cpp')) { Stop-Gagal 'CMakeLists belum berisi gta4_tu8_options.cpp (pasang fase A1 dulu)' }
if ($cmlText.Contains('src/gta4_switch_icons.cpp')) { Stop-Gagal 'CMakeLists sudah berisi gta4_switch_icons.cpp' }

$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\fase-a2-$ts"
New-Item -ItemType Directory -Force $bak | Out-Null
Copy-Item $xf, $cml $bak
Write-Host "Cadangan: $bak"

# sisip dari bawah ke atas supaya nomor baris tetap benar
$ins = @(
  '            // theft4-tu8 (2026-12-14, A6): a port may lay bytes over a read (gta4_switch_icons.cpp).',
  '            if (auto* overlay = g_xfile_read_overlay; overlay && bytes_read) {',
  '              uint8_t* read_data =',
  '                  buffer_physical_heap',
  '                      ? memory()->TranslatePhysical(buffer_physical_heap->GetPhysicalAddress(buffer_guest_address))',
  '                      : memory()->TranslateVirtual(buffer_guest_address);',
  '              overlay(file_->entry()->name(), file_->entry()->size(), byte_offset, read_data, bytes_read);',
  '            }')
$lines.InsertRange($ok[0] + 1, [string[]]$ins)
$decl = @(
  '',
  '// theft4-tu8 (2026-12-14, A6): set by the port to lay bytes over a successful read (null: none).',
  'void (*g_xfile_read_overlay)(std::string_view name, uint64_t file_size, uint64_t offset, uint8_t* data,',
  '                             size_t size) = nullptr;')
$lines.InsertRange($ns[0] + 1, [string[]]$decl)
$lines.Insert($ns[0], '#include <string_view>  // theft4-tu8 (A6)')
$raw = [IO.File]::ReadAllBytes($xf)
$bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
[IO.File]::WriteAllText($xf, ($lines -join $nl), (New-Object System.Text.UTF8Encoding($bom)))

Copy-Item (Join-Path $here 'gta4_switch_icons.cpp') $icon
$raw = [IO.File]::ReadAllBytes($cml)
$cbom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
$cnl = if ($cmlText.Contains("`r`n")) { "`r`n" } else { "`n" }
$out = New-Object System.Collections.Generic.List[string]; $added = 0
foreach ($l in ($cmlText -split "`r?`n", -1)) {
  $out.Add($l)
  if ($l.Trim().StartsWith('src/gta4_tu8_options.cpp')) { $out.Add('    src/gta4_switch_icons.cpp  # theft4-tu8 (2026-12-14): Switch button icons over xbox360.rpf reads (A6)'); $added++ }
}
if ($added -ne 1) { Copy-Item (Join-Path $bak 'xfile.cpp') $xf -Force; Remove-Item $icon; Stop-Gagal "baris options di CMakeLists ditemukan $added kali" }
[IO.File]::WriteAllText($cml, ($out -join $cnl), (New-Object System.Text.UTF8Encoding($cbom)))

Write-Host '--- periksa ---'
Select-String -Path $xf -SimpleMatch 'g_xfile_read_overlay' | ForEach-Object { Write-Host "xfile baris $($_.LineNumber): $($_.Line.Trim())" }
Select-String -Path $cml -SimpleMatch 'src/gta4_' | ForEach-Object { Write-Host "CMakeLists baris $($_.LineNumber): $($_.Line.Trim())" }
Write-Host "icons: $((Get-Item $icon).Length) byte"
Write-Host 'PASS'
