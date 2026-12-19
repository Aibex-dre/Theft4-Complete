# Installing Theft4 Complete

Commands are written for **cmd** on Windows. The examples use `C:\BTNX` (source), `C:\BTNX-BACKUP` (backups) and
`G:` (SD card); adjust them to your PC.

## 1. BigTheftNX-4 source

Follow `docs/BUILDING.md` in https://github.com/TheGabr0-AI/BigTheftNX-4. You need your own `default.xex` (TU8, PAL)
and game files. Make sure a plain build works before applying any patch.

## 2. Apply the patches (in order)

Run the folders in `source/installers/` **in order**. Each folder holds an installer and the files of that stage; the
installer looks for them next to itself. Every installer checks the hash of the file it replaces, backs it up to
`C:\BTNX-BACKUP\fase-...`, and stops without changing anything if the file is not the expected version.

| Folder | Script | What it adds |
|---|---|---|
| `1-gyro` | `PASANG-GYRO.ps1` | gyro aiming |
| `2-fase-a1` | `PASANG-FASE-A1.ps1` | shadow/reflection LOD options, +5 dB stereo (`downmix.cpp`) |
| `3-fase-a2` | `PASANG-FASE-A2.ps1` | Switch button icons (read hook in `xfile.cpp`) |
| `4-b2` | `PASANG-B2.ps1` | 66 / 50 / 40 Hz audio engine |
| `5-b3` | `PASANG-B3.ps1` | TU8 audio threads (`gta4_threads_rules.h`) |
| `6-b4a` | `PASANG-B4A.ps1` | hand-written LZX decoder (experimental; keep `gta4_hand_lzx = false`) |
| `7-b5` | `PASANG-B5.ps1` | Off option for shadows/reflections |
| `8-b6-episode` | `PASANG-B6-EPISODE.ps1`, then `...EPISODE2.ps1`, then `...EPISODE3.ps1` | episode launcher |
| `9-b7` | `PASANG-B7.ps1` | 40 / 30 / 25 % options |

```
powershell -ExecutionPolicy Bypass -File PASANG-xxx.ps1
```

The changes to existing BigTheftNX-4 files are also in `source/patches/` as diffs (to read, or to apply by hand with
`git apply`).

> The installers carry the hashes of specific file versions. If BigTheftNX-4 has changed since, they refuse; use the
> diffs and `source/app/src/` as the reference and adapt.

## 3. NRO name and icon

Icon: a 256x256 JPEG outside the source folder. Record its path once in the build cache:

```
powershell -Command "$p='C:\BTNX\ultimate\app\out\switch-lto\CMakeCache.txt'; (Get-Content $p) -replace '^THEFT4_SWITCH_ICON:FILEPATH=.*$','THEFT4_SWITCH_ICON:FILEPATH=C:/BTNX-MOD/icon/icon.jpg' | Set-Content -Encoding ASCII $p"
```

Build with a name and a version label:

```
set "THEFT4_NRO_NAME=Theft4 Complete" && set "THEFT4_BUILD_LABEL=B7" && cd /d C:\BTNX && tools\ultimate\build_switch.bat lto
```

## 4. SD card

- NRO -> `switch/theft4-ultimate/theft4-ultimate.nro`
- Your DLC packages -> `switch/theft4-ultimate/dlc/` (read in place, not extracted)
- Optional: `episode_bg.png` (1280x720, your own picture) and `assets/gta4_shader_list.txt` next to the NRO
- Then tune the game data ([SETTINGS.md](SETTINGS.md)) and create the forwarder ([FORWARDER.md](FORWARDER.md)).
