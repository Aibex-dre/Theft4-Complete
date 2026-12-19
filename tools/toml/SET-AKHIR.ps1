# SET-AKHIR.ps1 - menulis semua setelan akhir proyek GTA IV TU8 ke gta4.toml sekaligus.
# Satu cadangan dibuat dulu di C:\BTNX-BACKUP. Hanya kunci tingkat atas (di atas tabel pertama, mis. [input_p1])
# yang diubah; kunci yang belum ada ditambahkan tepat di atas tabel pertama.
param([string]$Toml = 'G:\switch\theft4-ultimate\gta4.toml')
$ErrorActionPreference = 'Stop'

$want = [ordered]@{
  # tampilan
  'blur_renut_stack_surface_headers'        = 'true'     # flicker fix NoFlicker
  'banjo_renut_all_surface_headers'         = 'true'     # flicker fix NoFlicker
  'gta4_shadow_lod_percent'                 = '55'       # batas aman tanpa kedip tekstur
  'gta4_reflection_lod_percent'             = '50'
  'banjo_renut_dynamic_resolution_handheld' = 'false'    # tidak membantu (GPU terbatas geometri)
  'frame_cap'                               = '"30"'
  # audio
  'audio_stereo_frame_gain'                 = '1.78'     # +5 dB
  'audio_stereo_frame_gain_all'             = 'true'
  'gta4_audio_engine_hz'                    = '40'
  'gta4_xaudio_thread_priority'             = '45'
  't4_prio_mixer'                           = '42'
  # thread
  't4_prio_main'                            = '57'
  't4_prio_render'                          = '-1'
  't4_prio_task_workers'                    = '58'
  't4_prio_anim_workers'                    = '58'
  't4_prio_streamer'                        = '46'
  't4_prio_host_render'                     = '-1'
  't4_core_host_render'                     = '0'
  't4_core_mixer'                           = '0'
  't4_core_streamer'                        = '3'
  't4_core_diskcache'                       = '3'
  't4_core_path_server'                     = '3'
  't4_core_guest_misc'                      = '3'
  't4_core_particles'                       = '0'
  't4_core_rage_audio'                      = '2'
  't4_core_audio_update'                    = '3'
  't4_core_xma_decoder'                     = '2'
  't4_core_log_writer'                      = '2'
  't4_core_task_workers'                    = '4'
  't4_core_anim_workers'                    = '4'
  't4_core_uam'                             = '3'
  't4_core_renut_bg'                        = '2'
  # yang sudah diuji dan tidak dipakai
  'ssasr_submit_worker'                     = 'false'
  'gta4_hand_lzx'                           = 'false'
}

if (-not (Test-Path $Toml)) { Write-Host "GAGAL: $Toml tidak ada (SD terpasang di G:?)"; exit 1 }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
New-Item -ItemType Directory -Force -Path 'C:\BTNX-BACKUP' | Out-Null
$bak = "C:\BTNX-BACKUP\gta4.toml.sebelum-akhir-$stamp"
Copy-Item $Toml $bak
Write-Host "Cadangan: $bak"

$lines = [System.Collections.Generic.List[string]]::new()
foreach ($l in [System.IO.File]::ReadAllLines($Toml)) { $lines.Add($l) }
$table = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim().StartsWith('[')) { $table = $i; break } }
if ($table -lt 0) { $table = $lines.Count }

$ubah = 0; $tambah = 0; $sama = 0
foreach ($k in $want.Keys) {
  $v = $want[$k]; $baru = "$k = $v"; $found = $false
  for ($i = 0; $i -lt $table; $i++) {
    if ($lines[$i] -match ('^\s*' + [regex]::Escape($k) + '\s*=')) {
      $found = $true
      $nilai = ($lines[$i] -replace '^[^=]*=\s*', '') -replace '\s+#.*$', ''
      if ($nilai.Trim() -eq $v) { $sama++ } else { $lines[$i] = $baru; $ubah++ }
    }
  }
  if (-not $found) { $lines.Insert($table, $baru); $table++; $tambah++ }
}
[System.IO.File]::WriteAllLines($Toml, $lines, (New-Object System.Text.UTF8Encoding($false)))

# periksa ulang
$cek = [System.IO.File]::ReadAllLines($Toml); $salah = 0
foreach ($k in $want.Keys) {
  $hit = $cek | Where-Object { $_ -match ('^\s*' + [regex]::Escape($k) + '\s*=') } | Select-Object -First 1
  $nilai = if ($hit) { (($hit -replace '^[^=]*=\s*', '') -replace '\s+#.*$', '').Trim() } else { '(tidak ada)' }
  if ($nilai -ne $want[$k]) { $salah++; Write-Host ("  SALAH  {0} = {1} (seharusnya {2})" -f $k, $nilai, $want[$k]) }
}
Write-Host ("{0} kunci: {1} diubah, {2} ditambahkan, {3} sudah benar" -f $want.Count, $ubah, $tambah, $sama)
if ($salah) { Write-Host "GAGAL: $salah kunci tidak sesuai"; exit 1 }
Write-Host "PASS"
