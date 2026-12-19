# AMBIL-FUNGSI.ps1 - hanya MEMBACA. Mengambil isi fungsi hasil generate (DEFINE_REX_FUNC(sub_XXXXXXXX))
# dari C:\BTNX\ultimate\app\generated\*.cpp ke Desktop\fungsi-<nama>.txt. Tidak mengubah file apa pun,
# aman dijalankan saat build sedang berjalan.
# Contoh: powershell -ExecutionPolicy Bypass -File AMBIL-FUNGSI.ps1 -Nama sub_82A23370,sub_821997F8
param([Parameter(Mandatory = $true)][string[]]$Nama)
$ErrorActionPreference = 'Stop'
$gen = 'C:\BTNX\ultimate\app\generated'
$files = Get-ChildItem $gen -Filter 'renut_recomp*.cpp'
foreach ($n in $Nama) {
  if ($n -notmatch '^sub_[0-9A-F]{8}$') { Write-Host "GAGAL: nama tidak sah: $n"; exit 1 }
  $out = Join-Path $env:USERPROFILE "Desktop\fungsi-$n.txt"
  $hit = Select-String -Path $files.FullName -Pattern ("^DEFINE_REX_FUNC\(" + $n + "\)") -List | Select-Object -First 1
  if (-not $hit) { Write-Host "$n : definisi tidak ditemukan"; continue }
  $lines = [IO.File]::ReadAllLines($hit.Path)
  $start = $hit.LineNumber - 1
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine("== $n di $($hit.Path) baris $($hit.LineNumber)")
  for ($j = $start; $j -lt $lines.Count; $j++) {
    [void]$sb.AppendLine($lines[$j])
    if ($j -gt $start -and $lines[$j] -match '^\}\s*$') { break }
  }
  [IO.File]::WriteAllText($out, $sb.ToString())
  Write-Host "$n : $out ($((Get-Item $out).Length) byte)"
}
Write-Host 'PASS'
