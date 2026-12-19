# SET-KEY.ps1 - mengatur satu kunci di gta4.toml SD, di atas tabel pertama ([input_p1]). Selalu dicadangkan dulu.
# Contoh: powershell -ExecutionPolicy Bypass -File SET-KEY.ps1 -Key gta4_hand_lzx -Value false
param([Parameter(Mandatory=$true)][string]$Key, [Parameter(Mandatory=$true)][string]$Value)
$ErrorActionPreference = 'Stop'
$toml = 'G:\switch\theft4-ultimate\gta4.toml'
$bakDir = 'C:\BTNX-BACKUP'
if ($Key -notmatch '^[A-Za-z0-9_]+$') { Write-Host "GAGAL: nama kunci tidak sah: $Key"; exit 1 }
if (-not (Test-Path $toml)) { Write-Host "GAGAL: $toml tidak ada (SD belum terpasang?)"; exit 1 }
New-Item -ItemType Directory -Force $bakDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = Join-Path $bakDir "gta4.toml.sebelum-$Key-$ts"
Copy-Item $toml $bak

$raw = [IO.File]::ReadAllBytes($toml)
$bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
$text = [IO.File]::ReadAllText($toml)
$nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$lines = [System.Collections.Generic.List[string]]($text -split "`r?`n", -1)
$table = $lines.FindIndex({ param($l) $l.Trim().StartsWith('[') })
if ($table -lt 0) { $table = $lines.Count }
$found = $false
for ($i = 0; $i -lt $table; $i++) {
  if ($lines[$i] -match "^\s*$([regex]::Escape($Key))\s*=") { $lines[$i] = "$Key = $Value"; $found = $true }
}
if (-not $found) { $lines.Insert($table, "$Key = $Value") }
[IO.File]::WriteAllText($toml, ($lines -join $nl), (New-Object System.Text.UTF8Encoding($bom)))
Write-Host "Cadangan: $bak"
Select-String -Path $toml -Pattern "^\s*$([regex]::Escape($Key))\s*=" | ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line)" }
Select-String -Path $toml -SimpleMatch '[input_p1]' | ForEach-Object { Write-Host "Baris $($_.LineNumber): $($_.Line)" }
Write-Host 'PASS'
