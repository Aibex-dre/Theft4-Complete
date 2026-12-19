# AMBIL-8D0.ps1 - hanya MEMBACA. Menyalin tiga fungsi game yang MEMBACA mask fase (+0x8D0 = 2256) ke satu file teks.
# Pakai: powershell -ExecutionPolicy Bypass -File AMBIL-8D0.ps1
$gen = 'C:\BTNX\ultimate\app\generated'
$out = Join-Path $env:USERPROFILE 'Downloads\fungsi-8d0.txt'
$target = @(
  @{ f = 'renut_recomp.28.cpp'; l = 21668 },
  @{ f = 'renut_recomp.61.cpp'; l = 20217 },
  @{ f = 'renut_recomp.91.cpp'; l = 4020 }
)
$sb = New-Object System.Text.StringBuilder
foreach ($t in $target) {
  $p = Join-Path $gen $t.f
  if (-not (Test-Path $p)) { Write-Host "GAGAL: $p tidak ada"; exit 1 }
  $lines = [System.IO.File]::ReadAllLines($p)
  $i = $t.l - 1
  $s = $i
  while ($s -gt 0 -and -not $lines[$s].StartsWith('DEFINE_REX_FUNC(')) { $s-- }
  $e = $i + 1
  while ($e -lt $lines.Length -and -not $lines[$e].StartsWith('DEFINE_REX_FUNC(')) { $e++ }
  if ($e - $s -gt 2500) { $e = [Math]::Min($lines.Length, $i + 1200); $s = [Math]::Max($s, $i - 1200) }
  [void]$sb.AppendLine("== $($t.f) baris $($t.l) (fungsi dari baris $($s + 1) sampai $e)")
  for ($k = $s; $k -lt $e; $k++) {
    $x = $lines[$k].Trim()
    # hanya komentar instruksi dan nama fungsi, supaya filenya kecil
    if ($x.StartsWith('//') -or $x.StartsWith('DEFINE_REX_FUNC(') -or $x.StartsWith('loc_')) { [void]$sb.AppendLine($x) }
  }
  [void]$sb.AppendLine('')
}
[System.IO.File]::WriteAllText($out, $sb.ToString())
Write-Host "Ditulis: $out"
Write-Host "PASS"
