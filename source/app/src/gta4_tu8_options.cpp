// theft4-tu8 (2026-12-14, Phase A5 of LOG v036): NoFlicker 1.1's LOD scales as menu options for the TU8 executable.
// NoFlicker 1.1 (Beta 2, disc 0.0.0.6) wrote a render phase's LOD distance scale (the float at +0x8D4, beside the phase
// mask at +0x8D0) in two functions. Their TU8 twins, found by the phase masks (each occurs once in both executables)
// and the same instructions around them (LOG v037):
//   sun shadows   disc 8260EF60 -> TU8 825245A8  (lis 0x0181 / ori 0x0987, stw +0x8D0 at 825245E4)
//   reflections   disc 8260BC80 -> TU8 82520BE0  (lis 0x0181 / ori 0x8887, stw +0x8D0 at 82520C18; the constructor)
// Neither function reads +0x8D4, so the scale is written after the game's own body returns (NoFlicker wrote it beside
// the mask). 100 % = the game's own value, left untouched (the default: nothing is written).
//   gta4_shadow_lod_percent      100 (off) .. 20; NoFlicker 1.1: 55 (B7: down to 20, the menu 40 / 30 / 25 too)
//   gta4_reflection_lod_percent  100 (off) .. 20; NoFlicker 1.1: 50
// Read when the phase is set up: a change applies from the next load (the menu row says so).
// Phase B2 (LOG v037): the game's audio engine loop, TU8 sub_82902420 (disc 828932B8; run by thread G 82902728),
// times one pass with a 15 ms target (the float 15.0f at 8209B3AC and the double 15.0 at 82070E48, folded into the
// generated code) and sleeps the rest: about 66 passes a second. NoFlicker 1.1 changed the target to 25 ms (40 Hz).
// Here the generated code stays as it is: the hook times the whole pass and, below the asked rate, sleeps on to the
// longer period (the game's own sleep already covers the first 15 ms).
//   gta4_audio_engine_hz  66 (the game's own, nothing added) / 50 / 40 (NoFlicker 1.1)
// Fase B5 (2026-12-18, "30 FPS at stock clocks"): 0 % switches the phase off whole. Its mask (+0x8D0, written by the two
// functions above) says which drawables take part in the phase; 0 lets none take part, so the phase draws nothing (no
// sun shadow casters, no reflected scene) and costs neither the game's render thread nor the GPU the per-draw work. The
// LOD scale never changes what a phase draws near the camera, and below 50 % it made the main view's textures flicker:
// a phase with no drawables touches no drawable's LOD at all. The menu rows step Full / 85 / 70 / 55 / 50 / Off.
#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>

#include <atomic>
#include <chrono>
#include <thread>
#include <bit>
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

#include "game_menu.h"

REXCVAR_DEFINE_INT32(gta4_shadow_lod_percent, 100, "Theft4/Performance",
                     "Sun shadow LOD distance in percent of the game's (100 = untouched; NoFlicker 1.1: 55; 0 = no sun shadows)")
    .range(0, 100);
REXCVAR_DEFINE_INT32(gta4_reflection_lod_percent, 100, "Theft4/Performance",
                     "Reflection LOD distance in percent of the game's (100 = untouched; NoFlicker 1.1: 50; 0 = no reflections)")
    .range(0, 100);
REXCVAR_DEFINE_INT32(gta4_audio_engine_hz, 66, "Theft4/Performance",
                     "Audio engine passes a second (66 = the game's own 15 ms; NoFlicker 1.1: 40)")
    .range(20, 66);

namespace {

void StoreScale(uint8_t* base, uint32_t self, int percent, const char* what) {
  if (percent >= 100 || self < 0x10000u || self >= 0xF0000000u)
    return;
  if (percent <= 0) {  // Fase B5: the phase off (its mask to 0: no drawable takes part in it)
    uint32_t old;
    std::memcpy(&old, base + self + 0x8D0u, 4);
    std::memset(base + self + 0x8D0u, 0, 4);
    static std::atomic<int> off_lines{0};
    if (off_lines.fetch_add(1, std::memory_order_relaxed) < 12)
      REXLOG_INFO("[lod] {} phase {:08X}: switched off (mask {:08X} -> 0)", what, self, __builtin_bswap32(old));
    return;
  }
  if (percent < 20)  // B7 (2026-12-19, the user: a 25 % row): 20 the floor (was 30)
    percent = 20;
  const float scale = float(percent) / 100.0f;
  const uint32_t be = __builtin_bswap32(std::bit_cast<uint32_t>(scale));
  std::memcpy(base + self + 0x8D4u, &be, 4);
  static std::atomic<int> lines{0};
  if (lines.fetch_add(1, std::memory_order_relaxed) < 8)
    REXLOG_INFO("[lod] {} phase {:08X}: LOD scale {:.2f}", what, self, scale);
}

}  // namespace

REX_EXTERN(__imp__sub_825245A8);
REX_HOOK_RAW(sub_825245A8) {  // sun shadow render phase (disc 8260EF60)
  const uint32_t self = ctx.r3.u32;
  __imp__sub_825245A8(ctx, base);
  StoreScale(base, self, REXCVAR_GET(gta4_shadow_lod_percent), "shadow");
}

REX_EXTERN(__imp__sub_82520BE0);
REX_HOOK_RAW(sub_82520BE0) {  // reflection render phase constructor (disc 8260BC80)
  const uint32_t self = ctx.r3.u32;
  __imp__sub_82520BE0(ctx, base);
  StoreScale(base, self, REXCVAR_GET(gta4_reflection_lod_percent), "reflection");
}

REX_EXTERN(__imp__sub_82902420);
REX_HOOK_RAW(sub_82902420) {  // audio engine pass (disc 828932B8): sleeps to its own 15 ms target
  const int hz = REXCVAR_GET(gta4_audio_engine_hz);
  if (hz >= 66 || hz < 20) {
    __imp__sub_82902420(ctx, base);
    return;
  }
  const auto t0 = std::chrono::steady_clock::now();
  __imp__sub_82902420(ctx, base);
  const auto period = std::chrono::microseconds(1000000 / hz);
  const auto spent = std::chrono::steady_clock::now() - t0;
  if (spent < period)
    std::this_thread::sleep_for(period - spent);
  static std::atomic<bool> said{false};
  if (!said.exchange(true, std::memory_order_relaxed))
    REXLOG_INFO("[audio-rate] audio engine at {} passes a second (period {} us; the game's own: 15000 us)", hz,
                1000000 / hz);
}

namespace theft4_tu8 {

// Called by gta4_gyro.cpp's menu rows (one row hook for the whole port): the two LOD rows after the gyro rows.
void AddOptionRows(std::vector<blur::GameMenuDialog::Setting>& rows) {
  using blur::GameMenuDialog;
  for (int which = 0; which < 2; ++which) {
    GameMenuDialog::Setting x;
    x.label = which == 0 ? "Sun shadow distance" : "Reflection distance";
    x.key = which == 0 ? "gta4_shadow_lod_percent" : "gta4_reflection_lod_percent";
    for (int p : {100, 85, 70, 55, 50, 40, 30, 25, 0}) {  // Fase B5: 0 = the phase off; B7: 40 / 30 / 25
      std::string label = p == 100 ? std::string("Full (game)") : p == 0 ? std::string("Off (fastest)")
                                                                          : std::to_string(p) + " %";
      x.choices.push_back({label, std::to_string(p), std::to_string(p)});
    }
    x.default_choice = 0;
    x.help = which == 0 ? "Lower = faster, fewer distant shadows. Off = no sun shadows at all (far fewer draws). "
                          "Applies from the next load."
                        : "Lower = faster, fewer distant reflections. Off = no reflected scene in cars, water and glass. "
                          "Applies from the next load.";
    x.always_in_file = true;
    rows.push_back(std::move(x));
  }
  GameMenuDialog::Setting a;
  a.label = "Audio engine rate";
  a.key = "gta4_audio_engine_hz";
  a.choices.push_back({"66 Hz (game)", "66", "66"});
  a.choices.push_back({"50 Hz", "50", "50"});
  a.choices.push_back({"40 Hz", "40", "40"});
  a.default_choice = 0;
  a.help = "Lower = less CPU for the game's audio engine. 40 Hz as in NoFlicker 1.1. Applies at once.";
  a.always_in_file = true;
  rows.push_back(std::move(a));
}

}  // namespace theft4_tu8
