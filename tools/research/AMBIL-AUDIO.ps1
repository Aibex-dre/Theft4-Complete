# AMBIL-AUDIO.ps1 - hanya MEMBACA. Mengambil teks fungsi sub_82902420 (loop mesin audio TU8)
# dari kode hasil generate, ke Desktop\fungsi-audio.txt. Tidak mengubah file apa pun.
$ErrorActionPreference = 'Stop'
$gen = 'C:\BTNX\ultimate\app\generated'
$out = Join-Path $env:USERPROFILE 'Desktop\fungsi-audio.txt'
$files = @('renut_recomp.47.cpp', 'renut_recomp.128.cpp')
$sb = New-Object System.Text.StringBuilder
foreach ($f in $files) {
  $p = Join-Path $gen $f
  if (-not (Test-Path $p)) { [void]$sb.AppendLine("== $f TIDAK ADA"); continue }
  $lines = [IO.File]::ReadAllLines($p)
  [void]$sb.AppendLine("== $f ($($lines.Count) baris)")
  $hits = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match 'sub_82902420') { $hits += $i; [void]$sb.AppendLine(("{0,7}: {1}" -f ($i + 1), $lines[$i].Trim())) }
  }
  # definisi fungsi: baris yang memuat nama fungsi dan diikuti '{' dalam 3 baris, bukan panggilan biasa
  foreach ($h in $hits) {
    $isDef = ($lines[$h] -notmatch 'sub_82902420\s*\(\s*ctx') -and ($lines[$h] -match '(FUNC|void)')
    if ($isDef) {
      [void]$sb.AppendLine("---- isi fungsi mulai baris $($h + 1) ----")
      $end = [Math]::Min($lines.Count - 1, $h + 900)
      for ($j = $h; $j -le $end; $j++) {
        [void]$sb.AppendLine($lines[$j])
        if ($j -gt $h + 2 -and $lines[$j] -match '^\}\s*$') { break }
      }
      [void]$sb.AppendLine("---- akhir ----")
    }
  }
}
[IO.File]::WriteAllText($out, $sb.ToString())
Write-Host "Selesai: $out ($((Get-Item $out).Length) byte)"
Write-Host 'PASS'
