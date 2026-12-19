// theft4-tu8 (2026-12-14, Phase A5 of LOG v036): NoFlicker 1.1's LOD scales as menu options for the TU8 executable.
// NoFlicker 1.1 (Beta 2, disc 0.0.0.6) wrote a render phase's LOD distance scale (the float at +0x8D4, beside the phase
// mask at +0x8D0) in two functions. Their TU8 twins, found by the phase masks (each occurs once in both executables)
// and the same instructions around them (LOG v037):
//   sun shadows   disc 8260EF60 -> TU8 825245A8  (lis 0x0181 / ori 0x0987, stw +0x8D0 at 825245E4)
//   reflections   disc 8260BC80 -> TU8 82520BE0  (lis 0x0181 / ori 0x8887, stw +0x8D0 at 82520C18; the constructor)
// Neither function reads +0x8D4, so the scale is written after the game's own body returns (NoFlicker wrote it beside
// the mask). 100 % = the game's own value, left untouched (the default: nothing is written).
//   gta4_shadow_lod_percent      100 (off) .. 30; NoFlicker 1.1: 55
//   gta4_reflection_lod_percent  100 (off) .. 30; NoFlicker 1.1: 50
// Read when the phase is set up: a change applies from the next load (the menu row says so).
#include <rex/cvar.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/ppc.h>

#include <atomic>
#include <bit>
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

#include "game_menu.h"

REXCVAR_DEFINE_INT32(gta4_shadow_lod_percent, 100, "Theft4/Performance",
                     "Sun shadow LOD distance in percent of the game's (100 = untouched; NoFlicker 1.1: 55)")
    .range(30, 100);
REXCVAR_DEFINE_INT32(gta4_reflection_lod_percent, 100, "Theft4/Performance",
                     "Reflection LOD distance in percent of the game's (100 = untouched; NoFlicker 1.1: 50)")
    .range(30, 100);

namespace {

void StoreScale(uint8_t* base, uint32_t self, int percent, const char* what) {
  if (percent >= 100 || self < 0x10000u || self >= 0xF0000000u)
    return;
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

namespace theft4_tu8 {

// Called by gta4_gyro.cpp's menu rows (one row hook for the whole port): the two LOD rows after the gyro rows.
void AddOptionRows(std::vector<blur::GameMenuDialog::Setting>& rows) {
  using blur::GameMenuDialog;
  for (int which = 0; which < 2; ++which) {
    GameMenuDialog::Setting x;
    x.label = which == 0 ? "Sun shadow distance" : "Reflection distance";
    x.key = which == 0 ? "gta4_shadow_lod_percent" : "gta4_reflection_lod_percent";
    for (int p : {100, 85, 70, 55, 50}) {
      std::string label = p == 100 ? std::string("Full (game)") : std::to_string(p) + " %";
      x.choices.push_back({label, std::to_string(p), std::to_string(p)});
    }
    x.default_choice = 0;
    x.help = "Lower = faster, fewer distant shadows/reflections. Applies from the next load.";
    x.always_in_file = true;
    rows.push_back(std::move(x));
  }
}

}  // namespace theft4_tu8
