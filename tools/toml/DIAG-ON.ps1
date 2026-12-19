# DIAG-ON.ps1 - nyalakan diagnostik di gta4.toml SD (dengan cadangan). Untuk kembali: DIAG-OFF (salin cadangan).
$ErrorActionPreference = 'Stop'
$toml = 'G:\switch\theft4-ultimate\gta4.toml'
$bakDir = 'C:\BTNX-BACKUP'
if (-not (Test-Path $toml)) { Write-Host "GAGAL: $toml tidak ada (SD belum terpasang?)"; exit 1 }
New-Item -ItemType Directory -Force $bakDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = Join-Path $bakDir "gta4.toml.sebelum-diag-dlc-$ts"
Copy-Item $toml $bak

$raw = [IO.File]::ReadAllBytes($toml)
$bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
$text = [IO.File]::ReadAllText($toml)
$nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$lines = [System.Collections.Generic.List[string]]($text -split "`r?`n", -1)

$want = [ordered]@{
  'switch_profile_stacks'            = 'true'
  'banjo_cpu_profiler'               = 'true'
  'banjo_stall_watch_quiet_seconds'  = '20'
  'stfs_read_verify'                 = 'true'
}
$table = $lines.FindIndex({ param($l) $l.Trim().StartsWith('[') })
if ($table -lt 0) { $table = $lines.Count }
foreach ($k in $want.Keys) {
  $found = $false
  for ($i = 0; $i -lt $table; $i++) {
    if ($lines[$i] -match "^\s*$([regex]::Escape($k))\s*=") { $lines[$i] = "$k = $($want[$k])"; $found = $true }
  }
  if (-not $found) { $lines.Insert($table, "$k = $($want[$k])"); $table++ }
}
[IO.File]::WriteAllText($toml, ($lines -join $nl), (New-Object System.Text.UTF8Encoding($bom)))
Write-Host "Cadangan: $bak"
foreach ($k in $want.Keys) { Select-String -Path $toml -Pattern "^\s*$([regex]::Escape($k))\s*=" | ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line)" } }
Select-String -Path $toml -SimpleMatch '[input_p1]' | ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line)" }
Write-Host 'PASS'
