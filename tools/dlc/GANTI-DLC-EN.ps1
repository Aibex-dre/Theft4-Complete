# GANTI-DLC-EN.ps1 - mengganti paket DLC berbahasa Portugis di SD dengan paket asli berbahasa Inggris,
# lalu memasang lagi setelan PERFORMA (cahaya, kepadatan, jarak) ke paket baru. Tidak ada yang dihapus:
#   paket lama + catatan "terpasang" lama + cadangan PERFORMA untuk paket lama -> C:\BTNX-BACKUP\dlc-portugis-<waktu>
# Pakai: powershell -ExecutionPolicy Bypass -File GANTI-DLC-EN.ps1   (PERFORMA-44.py dari tools/rpf disalin ke folder yang sama)
$ErrorActionPreference = 'Stop'
$sd    = 'G:\switch\theft4-ultimate'
$dlc   = "$sd\dlc"
$hdr   = "$sd\renut\0000000000000000\545407F2\Headers\00000002"
$en    = 'C:\BTNX-DLC-EN\545407F2\00000002'
$perf  = 'C:\BTNX-BACKUP\performa30'
$py    = 'C:\Program Files\Python313\python.exe'
$skrip = Join-Path $PSScriptRoot 'PERFORMA-44.py'
$lama  = @('730818697C2367FB739AFDDDAB22183F91F166D654', '857A8EB9668061FBCA5BDAE398574AFC11274A3854')
$baru  = [ordered]@{ 'B66716ED23BE790FCF1210AB932119501DC7405E54' = 1915875328;   # The Lost and Damned
                     'C7CE183800831B6FF277AAFC71B9B904C676354154' = 2011172864 }  # The Ballad of Gay Tony
$setelan = @('--jarak', '300', '--lod', '75', '--mobil', '70', '--eksposur', '100', '--pantulan', '50', '--kolom-asli', '35,37,53-55', '--lampu', '20', '--bloom', '30', '--gelap', '120', '--lumsore', '8', '--lumsore-mulai', '8', '--lumdelay', '0.3', '--lummax-siang', '2', '--hujan', '16384', '--eksposur-malam', '85', '--ambien-siang', '140', '--ambien-ruang', '140', '--ruang-lumdelay', '0.3', '--ruang-midgrey', '0.7', '--ruang-bloom', '30', '--ruang-postfx', '60')
function Gagal([string]$m) { Write-Host "GAGAL: $m"; exit 1 }

# --- periksa semua dulu ---
foreach ($p in $py, $skrip, $dlc, $perf) { if (-not (Test-Path $p)) { Gagal "$p tidak ada" } }
foreach ($k in $baru.Keys) {
  $f = Join-Path $en $k
  if (-not (Test-Path $f)) { Gagal "$f tidak ada" }
  if ((Get-Item $f).Length -ne $baru[$k]) { Gagal "$f ukurannya bukan $($baru[$k])" }
}
$adaLama = @($lama | Where-Object { Test-Path (Join-Path $dlc $_) })
$adaBaru = @($baru.Keys | Where-Object { Test-Path (Join-Path $dlc $_) })
$lain = @(Get-ChildItem $dlc -File | Where-Object { $lama -notcontains $_.Name -and -not $baru.Contains($_.Name) })
if ($lain.Count) { Gagal "ada file lain di $dlc ($($lain[0].Name)); tidak ada yang diubah" }
$perluC = ($adaLama | ForEach-Object { (Get-Item (Join-Path $dlc $_)).Length } | Measure-Object -Sum).Sum
$bebasC = (Get-PSDrive C).Free
if ($perluC -and $bebasC -lt $perluC + 1GB) { Gagal "ruang kosong di C: kurang ($([math]::Round($bebasC/1GB,1)) GB)" }

$ts  = Get-Date -Format 'yyyyMMdd-HHmmss'
$bak = "C:\BTNX-BACKUP\dlc-portugis-$ts"
New-Item -ItemType Directory -Force "$bak\dlc", "$bak\headers", "$bak\performa30\asli", "$bak\performa30\daerah" | Out-Null
Write-Host "Cadangan: $bak"

# --- 1. cadangan PERFORMA milik paket lama (supaya 'pulihkan' tidak menulis byte lama ke paket baru) ---
foreach ($k in $lama) {
  Get-ChildItem "$perf\asli" -File -Filter "$k.*" -ErrorAction SilentlyContinue | Move-Item -Destination "$bak\performa30\asli"
  Get-ChildItem "$perf\daerah" -File -Filter "$k.*" -ErrorAction SilentlyContinue | Move-Item -Destination "$bak\performa30\daerah"
}
Write-Host '1. cadangan PERFORMA paket lama dipindah'

# --- 2. catatan "terpasang" paket lama ---
foreach ($k in $lama) {
  $h = Join-Path $hdr "$k.header"
  if (Test-Path $h) { Move-Item $h "$bak\headers\" }
}
Write-Host '2. catatan terpasang paket lama dipindah'

# --- 3. paket lama dari SD ke PC ---
if ($adaLama.Count) {
  Write-Host "3. memindah $($adaLama.Count) paket lama ke PC (beberapa menit)..."
  robocopy $dlc "$bak\dlc" $adaLama /MOV /J /NP /NJH /NJS | Out-Null
  if ($LASTEXITCODE -ge 8) { Gagal "robocopy paket lama keluar dengan kode $LASTEXITCODE" }
  foreach ($k in $adaLama) {
    if (Test-Path (Join-Path $dlc $k)) { Gagal "$k masih di SD setelah dipindah" }
    if (-not (Test-Path (Join-Path "$bak\dlc" $k))) { Gagal "$k tidak sampai di $bak\dlc" }
  }
} else { Write-Host '3. paket lama sudah tidak ada di SD' }

# --- 4. paket Inggris ke SD ---
$salin = @($baru.Keys | Where-Object { -not (Test-Path (Join-Path $dlc $_)) -or (Get-Item (Join-Path $dlc $_)).Length -ne $baru[$_] })
if ($salin.Count) {
  Write-Host "4. menyalin $($salin.Count) paket Inggris ke SD (beberapa menit)..."
  robocopy $en $dlc $salin /J /NP /NJH /NJS | Out-Null
  if ($LASTEXITCODE -ge 8) { Gagal "robocopy paket Inggris keluar dengan kode $LASTEXITCODE" }
} else { Write-Host '4. paket Inggris sudah ada di SD' }
foreach ($k in $baru.Keys) {
  $f = Join-Path $dlc $k
  if (-not (Test-Path $f) -or (Get-Item $f).Length -ne $baru[$k]) { Gagal "$f tidak lengkap" }
}

# --- 5. setelan PERFORMA ke paket baru (game_root tetap sama) ---
Write-Host '5. PERFORMA-44 pasang:'
& $py $skrip pasang $sd $perf @setelan
if ($LASTEXITCODE -ne 0) { Gagal "PERFORMA-44 keluar dengan kode $LASTEXITCODE (paket Inggris sudah di SD; cadangan lama di $bak)" }
Get-ChildItem $dlc -File | ForEach-Object { Write-Host "dlc: $($_.Name) $($_.Length) byte" }
Write-Host 'PASS'
