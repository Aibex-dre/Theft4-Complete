# Recommended settings

## Game data (timecycle, density, distance) - `tools/rpf/PERFORMA-40.py`

Edits **your own** `common.rpf` and `xbox360.rpf` on the SD card and the DLC packages (TLAD / TBoGT, recognised by
their name), keeping every file the same size and backing up each part it writes. `pulihkan` (restore) puts everything
back byte for byte.

```
python PERFORMA-40.py pasang G:\switch\theft4-ultimate C:\BTNX-BACKUP\performa30 ^
  --jarak 300 --lod 75 --mobil 70 --eksposur 100 --pantulan 50 --kolom-asli 35,37,53-55 ^
  --lampu 20 --bloom 30 --gelap 120 --lumsore 8 --lumsore-mulai 7 --lumdelay 0.3 --lummax-siang 2 ^
  --hujan 16384 --eksposur-malam 85
```

Modes: `cek` (check only), `pasang` (apply), `pulihkan` (restore). `--kolom-asli` reads the game's original
timecycle from `--tc-asli` (default `C:\BTNX-RPF-ASLI\SD\xbox360.rpf`): your untouched `xbox360.rpf`.

| Option | Effect |
|---|---|
| `--jarak` | maximum draw distance (m) |
| `--lod`, `--mobil`, `--kepadatan` | detail distance, cars, pedestrians (%) |
| `--kolom-asli 35,37,53-55` | exposure, MidGrey and LumMin/LumMax/LumDelay from the original timecycle (correct cutscenes) |
| `--lumdelay 0.3` | slightly slower eye adaptation: no pumping; leaving an interior recovers in about 2 s |
| `--lummax-siang 2` | daytime adaptation range limited: brightness does not follow the sun's direction |
| `--lumsore 8 --lumsore-mulai 7` | street lights at 7-9 PM do not flicker; 3-6 PM is not darkened |
| `--eksposur-malam`, `--lampu`, `--bloom`, `--gelap` | night exposure, light coronas, bloom, night ambient light (%) |
| `--pantulan` | environment reflection (cars, glass) (%) |
| `--hujan` | rain particles (16384 = original) |
| `--eksposur` | exposure, all hours (%) |

## gta4.toml (keys in use)

| Key | Value | Notes |
|---|---|---|
| `frame_cap` | `"20"` | a stable 30 fps is not reached at stock clocks yet |
| `banjo_renut_dynamic_resolution_handheld` | `false` | does not help (the GPU load is in draw calls, not pixels) |
| `gta4_shadow_lod_percent` | `30` (or `0` = Off) | L+R+Up menu |
| `gta4_reflection_lod_percent` | `50` | L+R+Up menu |
| `ssasr_brightness` | `3` | port brightness; in-game brightness at 0 |
| `gta4_episode_launcher` | `true` | episode launcher |
| `gta4_episode_launcher_image` | `"episode_bg.png"` | launcher background (optional) |
| `s4ep2_prepare_shaders_list` | `"gta4_shader_list.txt"` | shaders prepared before playing |

`tools/toml/SET-KEY.ps1` writes one key with a backup:
`powershell -ExecutionPolicy Bypass -File SET-KEY.ps1 -Key frame_cap -Value '\"20\"'`.

## Known issues

- Rain particles are not drawn (pedestrians use umbrellas, but no rain falls): a renderer issue, under investigation.
- A sheen on Niko's leather jacket in daylight.
- A stable 30 fps at stock clocks is not reached yet.
