# BEDA-RPF.ps1 - hanya MEMBACA. Membandingkan rpf NoFlicker 1.1 (cadangan) dengan rpf asli game, byte demi byte,
# dan menulis semua daerah yang berbeda ke Downloads\beda-rpf.txt.
$pasangan = @(
  @{ n = 'xbox360.rpf'; a = 'C:\BTNX-RPF-ASLI\SD\xbox360.rpf'; b = 'C:\BTNX-BACKUP\rpf-sd-sebelum-tes-asli-20261219\xbox360.rpf' },
  @{ n = 'common.rpf';  a = 'C:\BTNX-RPF-ASLI\SD\common.rpf';  b = 'C:\BTNX-BACKUP\rpf-sd-sebelum-tes-asli-20261219\common.rpf' }
)
$out = Join-Path $env:USERPROFILE 'Downloads\beda-rpf.txt'
$sb = New-Object System.Text.StringBuilder
foreach ($p in $pasangan) {
  if (-not (Test-Path $p.a) -or -not (Test-Path $p.b)) { Write-Host "GAGAL: file $($p.n) tidak lengkap"; exit 1 }
  $a = [IO.File]::ReadAllBytes($p.a); $b = [IO.File]::ReadAllBytes($p.b)
  [void]$sb.AppendLine("== $($p.n): ukuran asli $($a.Length), NoFlicker $($b.Length)")
  $n = [Math]::Min($a.Length, $b.Length)
  $start = -1; $last = -1; $cnt = 0; $daerah = 0
  for ($i = 0; $i -lt $n; $i++) {
    if ($a[$i] -ne $b[$i]) {
      if ($start -lt 0) { $start = $i; $cnt = 0 }
      elseif ($i - $last -gt 2048) {
        [void]$sb.AppendLine(("{0:X8}-{1:X8} {2} byte beda" -f $start, $last, $cnt)); $daerah++
        $start = $i; $cnt = 0
      }
      $last = $i; $cnt++
    }
  }
  if ($start -ge 0) { [void]$sb.AppendLine(("{0:X8}-{1:X8} {2} byte beda" -f $start, $last, $cnt)); $daerah++ }
  [void]$sb.AppendLine("jumlah daerah: $daerah")
}
[IO.File]::WriteAllText($out, $sb.ToString())
Write-Host "Ditulis: $out"
Write-Host 'PASS'
