# Theft4 Complete

**GTA IV + Episodes from Liberty City (The Lost and Damned, The Ballad of Gay Tony) on Nintendo Switch.**
Patches, data scripts and guides on top of **BigTheftNX-4**, the static-recompilation port of the Xbox 360 version
(Title Update 8, PAL).

> **No game files are included, and none ever will be.** You need your own copy of GTA IV (Xbox 360, TU8) and of the
> DLC, dumped by you. This is an unofficial fan project, not affiliated with or endorsed by Rockstar Games, Take-Two
> Interactive, Microsoft or Nintendo. See [DISCLAIMER.md](DISCLAIMER.md).

---

## Features

| Feature | Details |
|---|---|
| **Episode launcher** | A **GTA IV / The Lost and Damned / The Ballad of Gay Tony** screen before the game starts. A DLC episode starts its own story; GTA IV resumes your last save. Optional background picture (`episode_bg.png`, 1280x720) next to the NRO. |
| **Shadow and reflection distance** | L+R+Up menu: Sun shadow / Reflection **Full, 85, 70, 55, 50, 40, 30, 25 %, Off**. |
| **Stable lighting** | Retuned timecycle: no exposure pumping while driving, daylight brightness independent of the sun's direction, no washed-out clear sky, no glaring street lights at night, correct cutscene brightness (`tools/rpf/PERFORMA-40.py`). |
| **Audio** | 40 Hz audio engine option, TU8 audio thread priorities (no crackling), +5 dB stereo. |
| **Gyro aiming** | Motion controls for aiming. |
| **Switch button icons** | Button prompts without touching the `.rpf` files. Needs a `switch_icons.bin` made from your own files (the generator is not included yet; without the file the feature stays idle). |
| **Shaders prepared before playing** | A list of shader variants (`assets/gta4_shader_list.txt`) is compiled once at the first start, so gameplay does not stutter on new shaders. |
| **English DLC** | A script that swaps DLC packages for the original English ones (`tools/dlc/GANTI-DLC-EN.ps1`). |

## Getting started

1. **Build the NRO** from the BigTheftNX-4 source (needs your own `default.xex`): see [docs/INSTALL.md](docs/INSTALL.md).
2. **Apply the Theft4 Complete patches** to that source (`source/installers/`, in order), then build.
3. **Tune your own game data** (timecycle, density, draw distance) with `tools/rpf/PERFORMA-40.py`:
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
