# Changelog

## B7 (not built yet)
### ADDED
- L+R+Up menu: Sun shadow / Reflection **40 %, 30 %, 25 %**; lower limit 20 % (was 30 %).

## B6.2 - 0.7.0-B6
### ADDED
- **Episode launcher**: GTA IV / The Lost and Damned / The Ballad of Gay Tony before the game starts; sharp bold text
  (the Switch system font); optional background `episode_bg.png`.
- NRO name and icon set at build time (`THEFT4_NRO_NAME`, `THEFT4_SWITCH_ICON`).
### FIXED
- A DLC chosen in the launcher starts its own story (not the GTA IV save), with no crash and no endless loading.

## Data settings (PERFORMA-31 to 44, no build)
### FIXED
- Interiors (168 rooms with their own lighting): too dark (internet cafe), pumping while walking, heavy bloom
  (cabaret club), a look that ignored the outside settings; also used by both DLC episodes.
- 6 PM darkening early (the evening light dampening now starts at 8 PM).
- Rain not visible: rain particle count restored to the original 16384 (`--hujan 16384`).
- Dark cutscenes (NoFlicker timecycle exposure/MidGrey columns; NoFlicker button texture restored to the original).
- Washed-out day/evening; exposure pumping while driving; brightness following the sun's direction; white clear sky.
- Glaring and flickering night lights at low camera angles; 3-6 PM too dark.
- Portuguese-language DLC replaced by the original English packages (`GANTI-DLC-EN.ps1`).
### CHANGED
- Draw distance 300 m, LOD 75 %, cars 70 %, pedestrians 50 %; environment reflection 50 %.

## B5
### ADDED
- **Off** option for sun shadows and reflections (render phase switched off: far fewer draw calls).

## B4a
### ADDED
- Hand-written LZX decoder (experimental, off by default).

## B3
### FIXED
- Crackling audio: TU8 addresses and priorities of the audio threads (mixer, RAGE Audio, streamer).

## B2
### ADDED
- Audio engine rate 66 / 50 / 40 Hz (menu).

## Phase A
### ADDED
- Gyro aiming; Switch button icons without editing the rpf; shadow/reflection distance; +5 dB stereo on every frame.
- Shaders prepared before playing (`gta4_shader_list.txt`, 6773 variants).
