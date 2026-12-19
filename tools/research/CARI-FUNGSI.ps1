# CARI-FUNGSI.ps1 - hanya MEMBACA. Mencari baris komentar instruksi yang cocok dengan -Pola di kode game yang dihasilkan,
# lalu menyalin fungsi pembungkusnya (hanya komentar instruksi dan label) ke Downloads\<Keluar>.
# Contoh: powershell -ExecutionPolicy Bypass -File CARI-FUNGSI.ps1 -Pola "bl 0x82a74c34" -Keluar fungsi-episode.txt
param(
  [Parameter(Mandatory = $true)][string[]]$Pola,
  [string]$Keluar = 'fungsi-cari.txt',
  [int]$Maks = 1500
)
# dari cmd, beberapa pola dalam satu argumen dipisah koma
$Pola = @($Pola | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$gen = 'C:\BTNX\ultimate\app\generated'
$out = Join-Path $env:USERPROFILE ('Downloads\' + $Keluar)
$sb = New-Object System.Text.StringBuilder
$jumlah = 0
foreach ($f in Get-ChildItem -Path $gen -Filter 'renut_recomp.*.cpp') {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $sudah = @{}
  for ($i = 0; $i -lt $lines.Length; $i++) {
    $x = $lines[$i]
    $kena = $false
    foreach ($p in $Pola) { if ($x.Contains($p)) { $kena = $true; break } }
    if (-not $kena) { continue }
    $s = $i
    while ($s -gt 0 -and -not $lines[$s].StartsWith('DEFINE_REX_FUNC(')) { $s-- }
    if ($sudah.ContainsKey($s)) { continue }
    $sudah[$s] = $true
    $e = $i + 1
    while ($e -lt $lines.Length -and -not $lines[$e].StartsWith('DEFINE_REX_FUNC(')) { $e++ }
    $jumlah++
    [void]$sb.AppendLine("== $($f.Name) baris $($i + 1): $($lines[$s].Trim())  (fungsi baris $($s + 1)-$e)")
    $n = 0
    for ($k = $s; $k -lt $e; $k++) {
      $y = $lines[$k].Trim()
      if ($y.StartsWith('//') -or $y.StartsWith('loc_')) {
        [void]$sb.AppendLine($y); $n++
        if ($n -ge $Maks) { [void]$sb.AppendLine('... (dipotong)'); break }
      }
    }
    [void]$sb.AppendLine('')
  }
}
[System.IO.File]::WriteAllText($out, $sb.ToString())
Write-Host "Fungsi ditemukan: $jumlah"
Write-Host "Ditulis: $out"
Write-Host 'PASS'
