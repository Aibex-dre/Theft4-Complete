# Recommended settings

## Game data (timecycle, density, distance) - `tools/rpf/PERFORMA-44.py`

Edits **your own** `common.rpf` and `xbox360.rpf` on the SD card and the DLC packages (TLAD / TBoGT, recognised by
their name), keeping every file the same size and backing up each part it writes. `pulihkan` (restore) puts everything
back byte for byte.

```
python PERFORMA-44.py pasang G:\switch\theft4-ultimate C:\BTNX-BACKUP\performa30 ^
  --jarak 300 --lod 75 --mobil 70 --eksposur 100 --pantulan 50 --kolom-asli 35,37,53-55 ^
  --lampu 20 --bloom 30 --gelap 120 --lumsore 8 --lumsore-mulai 8 --lumdelay 0.3 --lummax-siang 2 ^
  --hujan 16384 --eksposur-malam 85 --ambien-siang 140 ^
  --ambien-ruang 140 --ruang-lumdelay 0.3 --ruang-midgrey 0.7 --ruang-bloom 30 --ruang-postfx 60
```

Modes: `cek` (check only), `pasang` (apply), `pulihkan` (restore). `--kolom-asli` reads the game's original
timecycle from `--tc-asli` (default `C:\BTNX-RPF-ASLI\SD\xbox360.rpf`): your untouched `xbox360.rpf`.

**Interiors:** the `--ambien-ruang` and `--ruang-*` options edit the three `timecyclemodifiers*.dat` files (the
lighting of every interior). They must be the game's original ones: if NoFlicker or another mod replaced them, run
`tools/rpf/MODIFIER-ASLI.ps1` first (it copies them back from your untouched `xbox360.rpf`). The DLC packages have no
interior files of their own; both episodes use these.

| Option | Effect |
|---|---|
| `--jarak` | maximum draw distance (m) |
| `--lod`, `--mobil`, `--kepadatan` | detail distance, cars, pedestrians (%) |
| `--kolom-asli 35,37,53-55` | exposure, MidGrey and LumMin/LumMax/LumDelay from the original timecycle (correct cutscenes) |
| `--lumdelay 0.3` | slightly slower eye adaptation: no pumping; leaving an interior recovers in about 2 s |
| `--lummax-siang 2` | daytime adaptation range limited: brightness does not follow the sun's direction |
| `--lumsore 8 --lumsore-mulai 8` | street lights at 8-9 PM do not flicker; 3-7 PM is not darkened |
| `--eksposur-malam`, `--lampu`, `--bloom`, `--gelap` | night exposure, light coronas, bloom, night ambient light (%) |
| `--pantulan` | environment reflection (cars, glass) (%) |
| `--hujan` | rain particles (16384 = original) |
| `--eksposur` | exposure, all hours (%) |
| `--ambien-siang` | ambient light 6 AM-7 PM (%): brighter interiors lit by the outside, colours unchanged |
| `--ambien-ruang` | ambient light inside every interior (%) |
| `--ruang-lumdelay` | interiors: eye adaptation not instant (no pumping while walking) |
| `--ruang-midgrey` | interiors: lower limit of MidGrey (rooms that are too dark) |
| `--ruang-bloom` | interiors: bloom (%) |
| `--ruang-postfx` | interiors: how strongly a room's own look overrides the tuned outside look (%) |

## gta4.toml (keys in use)

| Key | Value | Notes |
|---|---|---|
| `frame_cap` | `"30"` | about 25 fps at stock clocks; a stable 30 fps is in progress |
| `banjo_renut_dynamic_resolution_handheld` | `false` | does not help (the GPU load is in draw calls, not pixels) |
| `gta4_shadow_lod_percent` | `30` (or `0` = Off) | L+R+Up menu |
| `gta4_reflection_lod_percent` | `50` | L+R+Up menu |
| `ssasr_brightness` | `3` | port brightness; in-game brightness at 0 |
| `gta4_episode_launcher` | `true` | episode launcher |
| `gta4_episode_launcher_image` | `"episode_bg.png"` | launcher background (optional) |
| `s4ep2_prepare_shaders_list` | `"gta4_shader_list.txt"` | shaders prepared before playing |

`tools/toml/SET-KEY.ps1` writes one key with a backup:
`powershell -ExecutionPolicy Bypass -File SET-KEY.ps1 -Key frame_cap -Value '\"30\"'`.

## Known issues

- A sheen on Niko's leather jacket in daylight.
- A stable 30 fps at stock clocks is not reached yet.
