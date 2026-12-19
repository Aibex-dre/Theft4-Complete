# Theft4 Complete

**GTA IV + Episodes from Liberty City (The Lost and Damned, The Ballad of Gay Tony) on Nintendo Switch.**
Patches, data scripts and guides on top of **BigTheftNX-4**, the static-recompilation port of the Xbox 360 version
(Title Update 8, PAL).

> **No game files are included, and none ever will be.** You need your own copy of GTA IV (Xbox 360, TU8) and of the
> DLC, dumped by you. This is an unofficial fan project, not affiliated with or endorsed by Rockstar Games, Take-Two
> Interactive, Microsoft or Nintendo. See [DISCLAIMER.md](DISCLAIMER.md).

---

## Status

**Playable from start to finish at stock clocks - no overclock needed.** GTA IV, The Lost and Damned and The Ballad of
Gay Tony all load and play (episode launcher, saves, missions, cutscenes).

| | |
|---|---|
| Clocks | stock (no overclock); handheld and docked |
| Frame rate | **25 fps** without overclock (frame cap 30) |
| Version | `0.7.0-B6` (more compatibility and features in progress) |
| In progress | a stable 30 fps at stock clocks |

## Features

| Feature | Details |
|---|---|
| **Episode launcher** | A **GTA IV / The Lost and Damned / The Ballad of Gay Tony** screen before the game starts. A DLC episode starts its own story; GTA IV resumes your last save. Optional background picture (`episode_bg.png`, 1280x720) next to the NRO. |
| **Shadow and reflection distance** | L+R+Up menu: Sun shadow / Reflection **Full, 85, 70, 55, 50, 40, 30, 25 %, Off**. |
| **Stable lighting** | Retuned timecycle: no exposure pumping while driving, daylight brightness independent of the sun's direction, no washed-out clear sky, no glaring street lights at night, correct cutscene brightness (`tools/rpf/PERFORMA-44.py`). |
| **Audio** | 40 Hz audio engine option, TU8 audio thread priorities (no crackling), +5 dB stereo. |
| **Gyro aiming** | Motion controls for aiming. |
| **Switch button icons** | Button prompts without touching the `.rpf` files. Needs a `switch_icons.bin` made from your own files (the generator is not included yet; without the file the feature stays idle). |
| **Shaders prepared before playing** | A list of shader variants (`assets/gta4_shader_list.txt`) is compiled once at the first start, so gameplay does not stutter on new shaders. |
| **English DLC** | A script that swaps DLC packages for the original English ones (`tools/dlc/GANTI-DLC-EN.ps1`). |

## Everything added and fixed so far

### Added
- **Episode launcher** before the game starts: GTA IV, The Lost and Damned, The Ballad of Gay Tony; sharp bold text in
  the Switch system font; optional background picture. DLC episodes start their own story.
- **DLC support**: both episodes read in place from the `dlc` folder (no unpacking); English DLC packages
  (`tools/dlc/GANTI-DLC-EN.ps1`); the lighting setup applied to the DLC timecycles too.
- **Shadow and reflection distance** in the L+R+Up menu: Full, 85, 70, 55, 50, 40, 30, 25 %, **Off** (Off switches the
  whole render phase off: thousands fewer draw calls a frame).
- **Audio engine rate** 66 / 50 / 40 Hz in the menu; **+5 dB** stereo on every audio frame.
- **Gyro aiming**.
- **Switch button icons** without editing the `.rpf` files (optional).
- **Shaders prepared before playing**: 6773 shader variants compiled once at the first start, then read from the
  cache - no shader stutter during gameplay.
- **Performance profile for stock clocks**: 30 fps cap (about 25 fps), sun shadows off or short, reflections at 50 %, draw distance
  300 m, LOD 75 %, cars 70 %, pedestrians 50 %; larger SD read windows for streaming.
- **Bench tab** (L+R+Up): records frame times, GPU, render thread and per-core load for performance reports.
- NRO **name and icon** set at build time; NSP forwarder guide (sphaira, 39-bit, 4 cores).

### Fixed
- **Crackling / radio-like audio**: TU8 addresses and priorities of the audio threads (mixer, RAGE Audio, streamer).
- **Texture flicker** (roads, buildings, lights flickering or going blurry).
- **Endless loading screen** when entering a DLC episode (the hand-written LZX decoder is kept off).
- **DLC in the wrong language** (Portuguese packages replaced by the original English ones).
- **DLC from the launcher**: no longer loads the GTA IV save into the episode, no crash, no endless loading.
- **Dark cutscenes** (timecycle exposure/MidGrey and the button texture restored to the original values).
- **Glossy, over-sharpened look** (the sharpening pass of the V2-9 shader removed).
- **Shader freezes** of up to 1.4 s (shader package and cache restored).
- **Lighting**: no exposure pumping while driving or turning the camera; daylight brightness no longer follows the
  sun's direction; clear sky no longer washed out; leaving an interior recovers in about 2 s; night street lights do
  not flicker at low camera angles; glaring car, street and traffic lights toned down; 3-6 PM no longer too dark.
- **White sheen on characters** from the environment reflection reduced.
- **Interiors** (all 168 rooms with their own lighting, e.g. the internet cafe and the cabaret club): no longer too dark, no exposure pumping while walking, no heavy bloom, and the same look as outside; also used by both DLC episodes.
- **6 PM** no longer darkens early.
- **Rain**: rain particles are drawn again (original particle count restored, `--hujan 16384`).

## Getting started

1. **Build the NRO** from the BigTheftNX-4 source (needs your own `default.xex`): see [docs/INSTALL.md](docs/INSTALL.md).
2. **Apply the Theft4 Complete patches** to that source (`source/installers/`, in order), then build.
3. **Tune your own game data** (timecycle, density, draw distance) with `tools/rpf/PERFORMA-44.py`:
   [docs/SETTINGS.md](docs/SETTINGS.md).
4. **Create an NSP forwarder with sphaira**, with **39-bit** and **4 cores enabled**:
   [docs/FORWARDER.md](docs/FORWARDER.md).

## Repository layout

```
source/app/src/        new files for BigTheftNX-4's app/src (episode launcher, LOD options, gyro, button icons)
source/patches/        changes to existing BigTheftNX-4 files (unified diffs)
source/installers/     one folder per stage (1-gyro ... 9-b7): installer script + that stage's files
tools/rpf/             scripts that edit your own game data on the SD card (timecyc, popcycle, visualsettings)
tools/dlc/             DLC scripts (switch to English packages, DLC timecycle)
tools/toml/            gta4.toml helpers
tools/research/        function finders for the recompiled code (for developers)
tools/nro-legacy/      old NRO patchers (history only)
assets/                gta4_shader_list.txt (shader variant list: hashes and constants only)
docs/                  install guide, settings, forwarder guide; docs/riwayat/ = development logs (Indonesian)
```

The scripts print their messages in Indonesian; every command and option is documented in English in `docs/`.

## Reporting bugs

Use **Issues** and pick a form (Crash, Visual, Performance). Include the logs from `switch/theft4-ultimate/logs/`
(`renut_001.log`, `rex_crash.log` if present), the NRO version (shown in sphaira, e.g. `0.7.0-B6`), your clocks and
your PERFORMA command. **Never upload game files, shader caches or keys of any kind.** Issues in any language are
welcome.

## Credits

- **BigTheftNX-4 by TheGabr0-AI** - https://github.com/TheGabr0-AI/BigTheftNX-4 (the GTA IV port this builds on;
  GPL-3.0 with additional terms, see [NOTICE.md](NOTICE.md)). Theft4 Complete is a **modified version**, not an
  official BigTheftNX-4 release.
- **ChanseyIsTheBest** (renut_nx_ultimate_base), **Tom Clay** (ReXGlue SDK), the **Xenia** team, **masterspike52**
  (reNut), **StevensND**, and every port credited in BigTheftNX-4's THIRD_PARTY_NOTICES.
- **NoFlicker 1.1** (community mod) - the starting point of the lighting and texture-flicker work.
- Theft4 Complete: **Aibex-dre**.

## License

GPL-3.0 ([LICENSE](LICENSE)), following BigTheftNX-4, including the section 7 additional terms in [NOTICE.md](NOTICE.md).
