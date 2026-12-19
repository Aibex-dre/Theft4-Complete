# CARI-DLC.ps1 - mencari paket DLC Xbox 360 GTA IV (title 545407F2) di semua drive. Hanya membaca.
$ErrorActionPreference = 'SilentlyContinue'
$found = 0
$drives = Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -gt 0 } | ForEach-Object { $_.Root }
foreach ($d in $drives) {
  Write-Host "Memeriksa $d ..."
  Get-ChildItem -Path $d -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Length -gt 1MB -and $_.FullName -notmatch '^[A-Z]:\\(Windows|ProgramData|\$Recycle\.Bin|System Volume Information)\\' } |
    ForEach-Object {
      $f = $_
      try {
        $s = [IO.File]::OpenRead($f.FullName)
        $h = New-Object byte[] 0x500
        $n = $s.Read($h, 0, $h.Length); $s.Close()
        if ($n -lt 0x500) { return }
        $magic = [Text.Encoding]::ASCII.GetString($h, 0, 4)
        if ($magic -ne 'LIVE' -and $magic -ne 'PIRS' -and $magic -ne 'CON ') { return }
        $title = '{0:X2}{1:X2}{2:X2}{3:X2}' -f $h[0x360], $h[0x361], $h[0x362], $h[0x363]
        $ctype = '{0:X2}{1:X2}{2:X2}{3:X2}' -f $h[0x344], $h[0x345], $h[0x346], $h[0x347]
        $name = [Text.Encoding]::BigEndianUnicode.GetString($h, 0x411, 0x80).Split([char]0)[0]
        $mb = [math]::Round($f.Length / 1MB)
        Write-Host ("{0} | {1} MB | {2} | title {3} | tipe {4} | {5}" -f $f.FullName, $mb, $magic, $title, $ctype, $name)
        $script:found++
      } catch { }
    }
}
Write-Host "SELESAI - paket Xbox 360 ditemukan: $found"
