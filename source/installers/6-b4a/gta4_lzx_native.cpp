// Theft4-NX (U46, doc 24 I6; GTA V NX and UnleashedRecomp do the same): GTA IV's streaming LZX decoder in native code.
//
// sub_829B0E80(decoder r3, frame size r4, input r5, input size r6, output r7, bytes-written r9) is the XDK's persistent
// LZX decoder (a 128 KiB window kept across calls; frames up to 32 KiB) that RAGE's pgStreamer::Worker threads call for
// each frame of a resource. Its body (app/generated, EU executable): stores input +11012, input end (input + size + 4)
// +11016, output +11020; MmQueryAddressProtect(output) -> byte +12260 = (protect & 0x600) != 0; sub_829B1838(decoder);
// r3 = sub_829B1568(decoder, frame size); +11972 (frames decoded) += 1; r3 < 0: *bytes = 0, returns 1; else *bytes =
// r3, +11024 (total) += r3, returns 0. sub_829B0E38 (the decoder's init and reset, from sub_829B0910) sets +11972 to 0.
// The same fields and offsets as gta4-recomp's gta4_lzx_hooks.cpp for the US executable (the same XDK code here).
//
// The native: rex::lzx::PersistentDecoder (libmspack, glue/rexglue-sdk-main's SDK), one per decoder address.
//  - verify: the native decodes each frame into a scratch buffer, then the game's own function runs (a re-entry flag
//    lets the hand native decline inside it) and writes the output: the two are compared. The game's result is always
//    the one used. A difference, or a native failure, turns the native off for good (logged): the game decodes alone.
//  - host: after gta4_hand_lzx_verify_frames frames verified with no difference (0: from the start), a decoder whose
//    every frame the native decoded (so its state is the game's) is decoded by the native alone: the bookkeeping above
//    in the same fields (and the import call), the output written once with its store cards (the renderer sees the
//    bytes change as with the game's stores), and sub_829B1838 / sub_829B1568 not run.
// A decoder first met with frames already decoded (its stream began before the native looked: never with the key
// latched at start) stays the game's until its next reset. A reset is seen by +11972 back at 0.
#include "renut_pch.h"

#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstring>
#include <string>
#include <memory>
#include <mutex>
#include <span>
#include <unordered_map>
#include <vector>

#include <rex/cvar.h>
#include <rex/logging.h>
#include <rex/memory.h>
#include <rex/system/lzx.h>

#include "cpu/gta4_lzx_native.h"

extern "C" void sub_82A21BF0(PPCContext& __restrict ctx, uint8_t* base);
extern "C" void __imp__MmQueryAddressProtect(PPCContext& __restrict ctx, uint8_t* base);

REXCVAR_DEFINE_INT32(gta4_hand_lzx_verify_frames, 4096, "Theft4/Enhancements",
                     "U46, gta4_hand_lzx: how many frames the native LZX decoder decodes beside the game's own and "
                     "compares before it decodes alone (0: alone from the start; -1: always both, the game's used)")
    .lifecycle(rex::cvar::Lifecycle::kInitOnly);
// Theft4-NX TU8 (Fase B4a, 2026-12-14): the first frames of EVERY stream (after each reset) are decoded beside the game's
// own and compared, also once the native decodes alone, so a stream the native cannot follow is found while the game's
// own state is still good (the game's result is the one used then; the native turns off). The TLAD runs of 2025-12-31
// (sessions 0039-0041) failed alone after 4096 good frames on one decoder: the game's state was stale by then and the
// resource failed for good (the loading screen came back).
REXCVAR_DEFINE_INT32(gta4_hand_lzx_stream_verify, 2, "Theft4/Enhancements",
                     "Fase B4a, gta4_hand_lzx: how many first frames of each stream (after each reset) the native "
                     "decodes beside the game's own and compares, even after gta4_hand_lzx_verify_frames (0: none)")
    .range(0, 64)
    .lifecycle(rex::cvar::Lifecycle::kInitOnly);

namespace theft4::lzx {
namespace {

constexpr uint32_t kWindowSizeOffset = 0x4;
constexpr uint32_t kInputBegin = 11012, kInputEnd = 11016, kOutput = 11020, kTotal = 11024;
constexpr uint32_t kFrames = 11972, kProtect = 12260;
constexpr uint32_t kWindow = 0x20000, kMaxFrame = 0x8000, kMaxInput = 0xFFFF, kPadding = 4;
// Fase B4a: the game's own decoder fields that only its decoding or a reset writes (the native's bookkeeping writes none
// of them): the window pointer, size and mask and R0-R2 (+0 .. +24), the bit buffer, its count and the saved position
// (+11952 .. +11964). While the native decodes a stream alone the game's code does not run for it, so a change there is
// the game resetting the decoder by a way that leaves +11972 as it was.
constexpr uint32_t kSnapA = 0, kSnapALen = 24, kSnapB = 11952, kSnapBLen = 12;

enum class State : uint8_t { kNative, kGame, kFailed };

struct Entry {
  std::mutex mutex;
  std::unique_ptr<rex::lzx::PersistentDecoder> decoder;
  State state = State::kGame;
  bool alone = false;         // the native decodes it alone: the game's own state is stale until its next reset
  uint32_t frames_after = 0;  // +11972 after this entry's last frame: another value = the game reset it
  std::vector<uint8_t> input;  // the frame's input copied first (host)
  uint32_t stream_frames = 0;  // Fase B4a: frames of this stream the native took (verify or alone), since its reset
  bool snap_valid = false;     // Fase B4a: snap holds the game's fields as they were when the native went alone
  uint8_t snap[kSnapALen + kSnapBLen] = {};
};

std::mutex g_mutex;
std::unordered_map<uint32_t, std::unique_ptr<Entry>> g_entries;
std::atomic<bool> g_off{false};             // a difference or a failure: the game decodes alone from then on
std::atomic<uint64_t> g_verified{0}, g_native{0}, g_game{0};
std::atomic<uint64_t> g_field_resets{0};      // Fase B4a: resets seen through the game's fields (not +11972)
thread_local bool t_inside = false;          // the game's own function is running (verify's reference)

uint32_t L32(const uint8_t* base, uint32_t a) {
  uint32_t v;
  std::memcpy(&v, base + a, 4);
  return __builtin_bswap32(v);
}
void S32(uint8_t* base, uint32_t a, uint32_t v) {
  v = __builtin_bswap32(v);
  std::memcpy(base + a, &v, 4);
  rex::memory::MarkStoreCardsAt(base, a, 4);
}
void S8(uint8_t* base, uint32_t a, uint8_t v) {
  base[a] = v;
  rex::memory::MarkStoreCardsAt(base, a, 1);
}
bool Range(uint32_t a, uint64_t n) { return n == 0 || (a != 0 && uint64_t(a) + n <= (uint64_t(1) << 32)); }

struct Args {
  uint32_t decoder, frame, input, input_size, output, bytes;
};

bool Valid(const uint8_t* base, const Args& a) {
  return a.frame <= kMaxFrame && a.input_size <= kMaxInput && Range(a.decoder, kProtect + 1) &&
         Range(a.input, uint64_t(a.input_size) + kPadding) && Range(a.output, a.frame) && Range(a.bytes, 4) &&
         L32(base, a.decoder + kWindowSizeOffset) == kWindow;
}

bool Promoted() {
  const int32_t n = REXCVAR_GET(gta4_hand_lzx_verify_frames);
  return n >= 0 && g_verified.load(std::memory_order_relaxed) >= uint64_t(n);
}

uint32_t StreamVerify() {
  static const uint32_t n = uint32_t(std::max(0, int(REXCVAR_GET(gta4_hand_lzx_stream_verify))));
  return n;
}

void TakeSnap(const uint8_t* base, uint32_t decoder, uint8_t* out) {
  std::memcpy(out, base + decoder + kSnapA, kSnapALen);
  std::memcpy(out + kSnapALen, base + decoder + kSnapB, kSnapBLen);
}

// Fase B4a: what the log needs to tell a missed reset from a frame the native cannot decode.
std::string Describe(const uint8_t* base, const Args& a, const Entry& e) {
  char buf[512];
  std::string s;
  if (Range(a.decoder, kProtect + 1)) {
    std::snprintf(buf, sizeof(buf),
                  "window %08X size %08X mask %08X R0 %08X R1 %08X R2 %08X bits %08X left %02X pos %08X "
                  "frames %u total %u; ",
                  L32(base, a.decoder), L32(base, a.decoder + 4), L32(base, a.decoder + 8), L32(base, a.decoder + 12),
                  L32(base, a.decoder + 16), L32(base, a.decoder + 20), L32(base, a.decoder + 11952),
                  unsigned(base[a.decoder + 11956]), L32(base, a.decoder + 11960), L32(base, a.decoder + kFrames),
                  L32(base, a.decoder + kTotal));
    s += buf;
  }
  std::snprintf(buf, sizeof(buf), "frame size %u, input %08X size %u, stream frame %u (%s); input:", a.frame, a.input,
                a.input_size, e.stream_frames, e.alone ? "alone" : "verified");
  s += buf;
  if (Range(a.input, a.input_size)) {
    const uint32_t n = std::min<uint32_t>(a.input_size, 32);
    for (uint32_t i = 0; i < n; ++i) {
      std::snprintf(buf, sizeof(buf), " %02X", base[a.input + i]);
      s += buf;
    }
  }
  return s;
}

void TurnOff(const uint8_t* base, const Args& a, const Entry& e, const char* why, uint32_t game_status,
             uint32_t game_size, size_t native_size) {
  if (!g_off.exchange(true)) {
    REXLOG_ERROR("[gta4-lzx] the native LZX decoder is OFF from now on ({}; decoder {:08X}, game status {} size {}, "
                 "native size {}; {} frames verified before, {} resets seen through the decoder's fields): the game "
                 "decodes alone",
                 why, a.decoder, game_status, game_size, native_size, g_verified.load(), g_field_resets.load());
    REXLOG_ERROR("[gta4-lzx] at the failure: {}", Describe(base, a, e));
  }
}

void Report() {
  const uint64_t n = g_native.load(std::memory_order_relaxed) + g_verified.load(std::memory_order_relaxed);
  if (n && (n & (n - 1)) == 0 && n >= 64)
    REXLOG_INFO("[gta4-lzx] {} frames verified, {} decoded natively alone, {} left to the game{}",
                g_verified.load(), g_native.load(), g_game.load(), g_off.load() ? " (native OFF)" : "");
}

Entry* EntryFor(uint32_t decoder) {
  std::lock_guard lock(g_mutex);
  auto& e = g_entries[decoder];
  if (!e)
    e = std::make_unique<Entry>();
  return e.get();
}

}  // namespace

bool Frame(PPCContext& __restrict ctx, uint8_t* base) {
  if (t_inside)
    return false;  // the game's own function, verify's reference
  const Args a{ctx.r3.u32, ctx.r4.u32, ctx.r5.u32, ctx.r6.u32, ctx.r7.u32, ctx.r9.u32};
  // shortcut: one entry per decoder address, never freed (RAGE keeps a few streaming decoders); a cap if that changes.
  Entry& e = *EntryFor(a.decoder);
  std::lock_guard lock(e.mutex);
  const uint32_t frames = Range(a.decoder, kProtect + 1) ? L32(base, a.decoder + kFrames) : 0xFFFFFFFFu;
  if (frames == 0) {  // a new stream or the game's reset: the game's state is its own again
    e.alone = false;
    e.snap_valid = false;
    e.stream_frames = 0;
    e.state = State::kGame;
    if (!g_off.load(std::memory_order_relaxed)) {
      if (!e.decoder)
        e.decoder = rex::lzx::PersistentDecoder::Create(kWindow);
      else if (!e.decoder->Reset())
        e.decoder.reset();
      e.state = e.decoder ? State::kNative : State::kFailed;
    }
  } else if (!e.alone && e.state == State::kNative && frames != e.frames_after) {
    e.state = State::kGame;  // the game decoded a frame the native did not see: its state is not the game's
  }
  // Fase B4a: a reset the counter did not show. The game's own fields changed while the native decoded the stream alone:
  // the game reset the decoder (its state is a new stream's again, as the native's is after its own reset), so this
  // stream starts over beside the game's, in verify.
  if (e.alone && e.snap_valid && e.state == State::kNative && Range(a.decoder, kProtect + 1)) {
    uint8_t now[kSnapALen + kSnapBLen];
    TakeSnap(base, a.decoder, now);
    if (std::memcmp(now, e.snap, sizeof(now)) != 0) {
      const uint64_t n = g_field_resets.fetch_add(1, std::memory_order_relaxed) + 1;
      if (n <= 8 || (n & (n - 1)) == 0)
        REXLOG_WARN("[gta4-lzx] decoder {:08X}: the game's fields changed while the native decoded alone ({} frames "
                    "into the stream; +11972 = {}): a reset; the stream starts over in verify ({} so far)",
                    a.decoder, e.stream_frames, frames, n);
      e.alone = false;
      e.snap_valid = false;
      e.stream_frames = 0;
      if (!e.decoder || !e.decoder->Reset())
        e.state = State::kFailed;
    }
  }
  if (!e.alone && (g_off.load(std::memory_order_relaxed) || e.state != State::kNative || !Valid(base, a))) {
    if (e.state == State::kNative && !Valid(base, a))
      e.state = State::kGame;  // the game decodes this frame: the native's state falls behind
    g_game.fetch_add(1, std::memory_order_relaxed);
    return false;
  }
  if (e.alone && (e.state != State::kNative || !Valid(base, a))) {
    // The native owns this stream (the game's state is stale): a frame it cannot take is a failed frame, as the
    // game's decoder answers a bad frame (status 1, nothing written).
    if (e.state == State::kNative)  // Fase B4a: say so (this failed the frame silently)
      TurnOff(base, a, e, "a frame the native cannot take while it decodes alone", 1, 0, 0);
    e.state = State::kFailed;
    if (Range(a.bytes, 4))
      S32(base, a.bytes, 0);
    ctx.r3.u64 = 1;
    return true;
  }
  e.input.resize(size_t(a.input_size) + kPadding);
  std::memcpy(e.input.data(), base + a.input, e.input.size());

  if (!e.alone && (!Promoted() || e.stream_frames < StreamVerify())) {
    // verify: the native into scratch, then the game's own function (its output is the one kept), then compare.
    static thread_local std::vector<uint8_t> scratch;
    scratch.resize(a.frame);
    const rex::lzx::DecodeFrameResult r = e.decoder->DecodeFrame(e.input, std::span<uint8_t>(scratch.data(), a.frame));
    t_inside = true;
    sub_82A21BF0(ctx, base);
    t_inside = false;
    e.frames_after = L32(base, a.decoder + kFrames);
    const uint32_t status = ctx.r3.u32, size = L32(base, a.bytes);
    const bool same = r && status == 0 && size == r.bytes_written &&
                      std::memcmp(base + a.output, scratch.data(), size) == 0;
    ++e.stream_frames;
    if (!same) {
      e.state = State::kFailed;
      TurnOff(base, a, e, !r ? "native decode failed" : status ? "the game's decode failed" : "output differs", status,
              size, r.bytes_written);
    } else {
      g_verified.fetch_add(1, std::memory_order_relaxed);
      Report();
    }
    return true;
  }

  // host: the game's bookkeeping, the native's output. From here the stream is the native's until the game resets it.
  if (!e.alone && Range(a.decoder, kProtect + 1)) {  // Fase B4a: the game's fields as it left them
    TakeSnap(base, a.decoder, e.snap);
    e.snap_valid = true;
  }
  e.alone = true;
  ++e.stream_frames;
  S32(base, a.decoder + kInputBegin, a.input);
  S32(base, a.decoder + kInputEnd, a.input + a.input_size + kPadding);
  S32(base, a.decoder + kOutput, a.output);
  const uint64_t r3 = ctx.r3.u64;
  ctx.r3.u64 = a.output;
  __imp__MmQueryAddressProtect(ctx, base);
  S8(base, a.decoder + kProtect, (ctx.r3.u32 & 0x600u) != 0 ? 1 : 0);
  ctx.r3.u64 = r3;
  const rex::lzx::DecodeFrameResult r =
      e.decoder->DecodeFrame(e.input, std::span<uint8_t>(base + a.output, a.frame));
  if (a.frame)
    rex::memory::MarkStoreCardsAt(base, a.output, a.frame);
  S32(base, a.decoder + kFrames, frames + 1);
  e.frames_after = frames + 1;
  if (!r) {
    // The game's stream state was given up when the native took it alone: a failure is the game's failure status.
    e.state = State::kFailed;
    TurnOff(base, a, e, "native decode failed (alone)", 1, 0, r.bytes_written);
    S32(base, a.bytes, 0);
    ctx.r3.u64 = 1;
    return true;
  }
  S32(base, a.bytes, uint32_t(r.bytes_written));
  S32(base, a.decoder + kTotal, L32(base, a.decoder + kTotal) + uint32_t(r.bytes_written));
  ctx.r3.u64 = 0;
  g_native.fetch_add(1, std::memory_order_relaxed);
  Report();
  return true;
}

}  // namespace theft4::lzx
