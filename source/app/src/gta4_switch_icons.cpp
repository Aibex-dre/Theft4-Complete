// theft4-tu8 (2026-12-14, Phase A6 of LOG v036): Switch button icons without changing any .rpf on the SD card.
// NoFlicker 1.1 rewrote one resource inside xbox360.rpf: /textures/buttons_360.xtd (the button icons; its TOC entry and
// every other file unchanged). Here the same bytes are laid over the game's read of that resource instead
// (rex::system::g_xfile_read_overlay, xfile.cpp): the file on the card stays the game's own.
// switch_icons.bin beside the NRO (made from the player's own files; game data, private), little endian:
//   "T4OV" u32 version 1, u32 count, then per entry: char name[32] (zero padded), u64 file size, u64 offset,
//   u32 length, u32 CRC-32 of the game's bytes, u32 CRC-32 of the new bytes, then the new bytes.
// A read that holds a whole entry is checked against the game's CRC first: other bytes (another release of the
// game, a modded archive) leave the read untouched (logged once). A read that holds only a part is left alone.
//   gta4_switch_icons  true: lay the icons over (default true; nothing happens without switch_icons.bin)
#include <rex/cvar.h>
#include <rex/logging.h>

#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <mutex>
#include <string>
#include <string_view>
#include <vector>

REXCVAR_DEFINE_BOOL(gta4_switch_icons, true, "Theft4/Enhancements",
                    "Switch button icons (switch_icons.bin beside the NRO laid over xbox360.rpf's reads); read once")
    .lifecycle(rex::cvar::Lifecycle::kInitOnly);

namespace rex::system {
extern void (*g_xfile_read_overlay)(std::string_view name, uint64_t file_size, uint64_t offset, uint8_t* data,
                                    size_t size);
}
namespace banjo::renut_gpu {
std::filesystem::path NextToExecutable(const std::string& path);
}

namespace {

struct Entry {
  std::string name;
  uint64_t file_size = 0, offset = 0;
  uint32_t crc_old = 0, crc_new = 0;
  std::vector<uint8_t> data;
  std::atomic<int> applied{0}, mismatched{0};
};
std::vector<Entry*> g_entries;

uint32_t Crc32(const uint8_t* p, size_t n) {
  static uint32_t table[256];
  static std::once_flag once;
  std::call_once(once, [] {
    for (uint32_t i = 0; i < 256; ++i) {
      uint32_t c = i;
      for (int k = 0; k < 8; ++k)
        c = (c & 1) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
      table[i] = c;
    }
  });
  uint32_t c = 0xFFFFFFFFu;
  for (size_t i = 0; i < n; ++i)
    c = table[(c ^ p[i]) & 0xFF] ^ (c >> 8);
  return c ^ 0xFFFFFFFFu;
}

bool EqualNoCase(std::string_view a, std::string_view b) {
  if (a.size() != b.size())
    return false;
  for (size_t i = 0; i < a.size(); ++i) {
    char x = a[i], y = b[i];
    if (x >= 'A' && x <= 'Z') x = char(x + 32);
    if (y >= 'A' && y <= 'Z') y = char(y + 32);
    if (x != y)
      return false;
  }
  return true;
}

void Overlay(std::string_view name, uint64_t file_size, uint64_t offset, uint8_t* data, size_t size) {
  for (Entry* e : g_entries) {
    if (e->file_size != file_size || !EqualNoCase(e->name, name))
      continue;
    const uint64_t end = e->offset + e->data.size();
    if (offset > e->offset || offset + size < end)
      continue;  // not the whole entry in this read: left alone
    uint8_t* at = data + (e->offset - offset);
    if (Crc32(at, e->data.size()) != e->crc_old) {
      if (e->mismatched.fetch_add(1, std::memory_order_relaxed) == 0)
        REXLOG_WARN("[icons] {} at {}: not the expected game bytes, left as they are", e->name, e->offset);
      continue;
    }
    std::memcpy(at, e->data.data(), e->data.size());
    if (e->applied.fetch_add(1, std::memory_order_relaxed) == 0)
      REXLOG_INFO("[icons] Switch button icons laid over {} at {} ({} bytes)", e->name, e->offset, e->data.size());
  }
}

void Load() {
  if (!REXCVAR_GET(gta4_switch_icons))
    return;
  const std::string path = banjo::renut_gpu::NextToExecutable("switch_icons.bin").string();
  FILE* f = std::fopen(path.c_str(), "rb");
  if (!f) {
    REXLOG_INFO("[icons] no switch_icons.bin beside the NRO: the game's own icons");
    return;
  }
  std::vector<uint8_t> b;
  uint8_t buf[65536];
  for (size_t n; (n = std::fread(buf, 1, sizeof(buf), f)) > 0;)
    b.insert(b.end(), buf, buf + n);
  std::fclose(f);
  auto u32 = [&](size_t o) { uint32_t v; std::memcpy(&v, &b[o], 4); return v; };
  auto u64 = [&](size_t o) { uint64_t v; std::memcpy(&v, &b[o], 8); return v; };
  if (b.size() < 12 || std::memcmp(b.data(), "T4OV", 4) != 0 || u32(4) != 1) {
    REXLOG_WARN("[icons] switch_icons.bin: not a version 1 overlay file, ignored");
    return;
  }
  const uint32_t count = u32(8);
  size_t o = 12;
  std::vector<Entry*> loaded;
  for (uint32_t i = 0; i < count; ++i) {
    if (o + 32 + 8 + 8 + 12 > b.size())
      break;
    auto* e = new Entry;
    e->name.assign(reinterpret_cast<const char*>(&b[o]), strnlen(reinterpret_cast<const char*>(&b[o]), 32));
    e->file_size = u64(o + 32);
    e->offset = u64(o + 40);
    const uint32_t len = u32(o + 48);
    e->crc_old = u32(o + 52);
    e->crc_new = u32(o + 56);
    o += 60;
    if (o + len > b.size()) {
      delete e;
      break;
    }
    e->data.assign(b.begin() + o, b.begin() + o + len);
    o += len;
    if (Crc32(e->data.data(), len) != e->crc_new) {
      REXLOG_WARN("[icons] switch_icons.bin entry {}: damaged (CRC), ignored", i);
      delete e;
      continue;
    }
    loaded.push_back(e);
  }
  if (loaded.empty()) {
    REXLOG_WARN("[icons] switch_icons.bin: no usable entry");
    return;
  }
  g_entries = std::move(loaded);
  rex::system::g_xfile_read_overlay = &Overlay;
  REXLOG_INFO("[icons] switch_icons.bin: {} entr{} ready", g_entries.size(), g_entries.size() == 1 ? "y" : "ies");
}

// Set at static init; the first read loads switch_icons.bin (the cvars and the NRO's folder are known by then) and
// either keeps Overlay or takes the hook away.
std::atomic<bool> g_ready{false};
std::mutex g_load_mutex;
void FirstRead(std::string_view name, uint64_t file_size, uint64_t offset, uint8_t* data, size_t size) {
  {
    std::lock_guard<std::mutex> lock(g_load_mutex);
    if (!g_ready.load(std::memory_order_acquire)) {
      rex::system::g_xfile_read_overlay = nullptr;
      Load();  // sets the hook to Overlay when switch_icons.bin is usable
      g_ready.store(true, std::memory_order_release);
    }
  }
  if (!g_entries.empty())
    Overlay(name, file_size, offset, data, size);
}

const bool g_registered = [] {
  rex::system::g_xfile_read_overlay = &FirstRead;
  return true;
}();

}  // namespace
