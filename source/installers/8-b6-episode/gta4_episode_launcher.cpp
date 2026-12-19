// theft4-tu8 (2026-12-19, B6; the user: "Tambahkan pemilihan episode (GTA IV/DLC) di saat sebelum masuk gameplay"): the
// episode launcher. Before the game starts its first episode after boot, a full-screen choice like the PC Complete
// Edition's: GTA IV on the left, Episodes from Liberty City on the right (The Lost and Damned / The Ballad of Gay Tony),
// Quit below. The picture behind it is a PNG beside the NRO (gta4_episode_launcher_image, 1280x720 best); without it a
// plain dark screen with the titles as text. Nothing of Rockstar's is in the NRO.
//
// The game (TU8, the generated code): sub_82141F00(episode, ...) starts an episode. It writes the number to the global
// 0x82B39518 (0 GTA IV, 1 TLAD, 2 TBoGT), turns the episode's package on (sub_8221A038), mounts it (sub_82219C08),
// loads its content (sub_8221A198; on a failure the global goes back to 0 and GTA IV starts), sets the subsystems up
// again and loads the level (sub_821FD340, sub_821417C8). Its callers: sub_82142B10 (a new game, the episode from
// 0x82B394F8, zeroed at boot), sub_821429E8 (a restart), sub_82142DC0 (a save loaded: the save's episode), and the main
// loop sub_82142230. The hook asks only at the first call, and changes its first argument only when that is 0 (GTA IV):
// every later call (the game's own episode menu, saves, restarts) is untouched. B6.2: an episode chosen there starts
// with no save (r4 0) and the boot is told no save was loaded (the hook returns 0), so it does not wait for one.
//
// The game's thread waits in the hook while the dialog is drawn (Renut's overlay pump presents it with no game frame,
// as the shader preparation screen). No dialog drawn within 8 s (another renderer, no overlay): GTA IV, as before.
#include "gta4_episode_launcher.h"

#include <algorithm>
#include <atomic>
#include <cfloat>
#include <cmath>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#include <imgui.h>

#include <rex/cvar.h>
#include <rex/filesystem.h>
#include <rex/hook.h>
#include <rex/logging.h>
#include <rex/memory/utils.h>
#include <rex/platform.h>
#include <rex/ppc.h>
#include <rex/runtime.h>
#include <rex/system/xmemory.h>
#include <rex/ui/imgui_dialog.h>
#include <rex/ui/imgui_drawer.h>
#include <rex/ui/immediate_drawer.h>

#define STB_IMAGE_STATIC
#define STB_IMAGE_IMPLEMENTATION
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_NO_STDIO
#define STBI_NO_HDR
#define STBI_NO_LINEAR
#if defined(__clang__) || defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wsign-compare"
#pragma GCC diagnostic ignored "-Wmissing-field-initializers"
#endif
#include "../../sdk/thirdparty/stb/stb_image.h"
#if defined(__clang__) || defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

REXCVAR_DEFINE_BOOL(gta4_episode_launcher, true, "Theft4/Episodes",
                    "Before the first episode starts: a screen to choose GTA IV, The Lost and Damned or The Ballad of "
                    "Gay Tony (the DLC must be installed; a DLC that does not load starts GTA IV). false: GTA IV starts "
                    "as before. Read at start")
    .lifecycle(rex::cvar::Lifecycle::kInitOnly);
REXCVAR_DEFINE_STRING(gta4_episode_launcher_image, "episode_bg.png", "Theft4/Episodes",
                      "The launcher's picture, a PNG or JPEG beside the NRO (1280x720 best, at most 4096x4096); a file "
                      "that is missing or unreadable: a plain dark screen. Read at start")
    .lifecycle(rex::cvar::Lifecycle::kInitOnly);

namespace {

constexpr uint32_t kCurrentEpisode = 0x82B39518;  // sub_82141F00 writes it; 0 GTA IV, 1 TLAD, 2 TBoGT
constexpr int kQuit = 3;

uint32_t LoadGuest(uint32_t address) {
  auto* runtime = rex::Runtime::instance();
  uint8_t* p = runtime && runtime->memory() ? runtime->memory()->TranslateVirtual<uint8_t*>(address) : nullptr;
  return p ? rex::memory::load_and_swap<uint32_t>(p) : 0xFFFFFFFFu;
}

int64_t NowMs() {
  return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch())
      .count();
}

// ---- The question, between the game's thread and the UI thread ----
std::mutex g_mutex;
std::condition_variable g_cv;
std::atomic<bool> g_asking{false};
bool g_answered = false;
int g_answer = 0;
std::atomic<int64_t> g_last_draw_ms{0};

void Answer(int choice) {
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    if (g_answered)
      return;
    g_answered = true;
    g_answer = choice;
  }
  g_cv.notify_all();
}

// The game's thread: shows the screen and waits for the player's choice (0, 1, 2 or kQuit).
int Ask() {
  {
    std::lock_guard<std::mutex> lock(g_mutex);
    g_answered = false;
    g_answer = 0;
  }
  g_last_draw_ms.store(0);
  const int64_t asked = NowMs();
  g_asking.store(true);
  std::unique_lock<std::mutex> lock(g_mutex);
  while (!g_answered) {
    g_cv.wait_for(lock, std::chrono::milliseconds(250));
    if (!g_answered && g_last_draw_ms.load() == 0 && NowMs() - asked > 8000) {
      REXLOG_WARN("[episode] the launcher was not drawn within 8 s (no overlay): GTA IV starts");
      g_answered = true;
      g_answer = 0;
    }
  }
  g_asking.store(false);
  return g_answer;
}

// ---- The picture ----
struct Picture {
  int width = 0, height = 0;
  std::vector<uint8_t> rgba;
};

bool ReadPicture(Picture& out) {
  const std::string name = REXCVAR_GET(gta4_episode_launcher_image);
  if (name.empty())
    return false;
  const std::string path = (rex::filesystem::GetExecutableFolder() / name).string();
  FILE* f = std::fopen(path.c_str(), "rb");
  if (!f) {
    REXLOG_INFO("[episode] no picture {}: the plain screen", path);
    return false;
  }
  std::vector<uint8_t> bytes;
  bool ok = std::fseek(f, 0, SEEK_END) == 0;
  const long size = ok ? std::ftell(f) : -1;
  ok = ok && size > 0 && size < (32 << 20) && std::fseek(f, 0, SEEK_SET) == 0;
  if (ok) {
    bytes.resize(size_t(size));
    ok = std::fread(bytes.data(), 1, bytes.size(), f) == bytes.size();
  }
  std::fclose(f);
  int w = 0, h = 0, n = 0;
  if (!ok || !stbi_info_from_memory(bytes.data(), int(bytes.size()), &w, &h, &n) || w <= 0 || h <= 0 || w > 4096 ||
      h > 4096) {
    REXLOG_WARN("[episode] picture {} unreadable: the plain screen", path);
    return false;
  }
  stbi_uc* pixels = stbi_load_from_memory(bytes.data(), int(bytes.size()), &w, &h, &n, 4);
  if (!pixels) {
    REXLOG_WARN("[episode] picture {} did not decode: the plain screen", path);
    return false;
  }
  out.width = w;
  out.height = h;
  out.rgba.assign(pixels, pixels + size_t(w) * size_t(h) * 4);
  stbi_image_free(pixels);
  REXLOG_INFO("[episode] picture {}: {}x{}", path, w, h);
  return true;
}

// ---- Fonts: the console's shared font, baked at the sizes the screen draws (the Switch drawer's atlas is fixed: another
// size would be scaled and blurred); bold by drawing each text twice, a pixel apart ----
#if REX_PLATFORM_SWITCH
extern "C" {
struct EpisodePlFontData {
  uint32_t type, offset, size;
  void* address;
};
uint32_t plInitialize(int service_type);
uint32_t plGetSharedFontByType(EpisodePlFontData* font, int shared_font_type);
}
#endif
constexpr float kBaked[] = {32.0f, 46.0f, 48.0f, 69.0f};  // 720 lines: items, PLAY; 1080 lines: the same
ImFont* g_fonts[4] = {};

// The baked font nearest above (or the largest) for a size in pixels, and that size; else the current font.
ImFont* PickFont(float px, float& size) {
  ImGuiIO& io = ImGui::GetIO();
  for (int i = 0; i < 4; ++i)
    if (g_fonts[i] && io.Fonts && io.Fonts->Fonts.contains(g_fonts[i]) && (px <= kBaked[i] + 0.5f || i == 3)) {
      size = px <= kBaked[i] + 0.5f ? px : kBaked[i];
      if (std::abs(size - kBaked[i]) < 6.0f) size = kBaked[i];  // its own size: sharp
      return g_fonts[i];
    }
  size = px;
  return ImGui::GetFont();
}

// ---- The screen ----
const ImU32 kYellow = IM_COL32(252, 175, 23, 255);  // GTA IV's menu yellow
const ImU32 kWhite = IM_COL32(235, 235, 235, 255);
const ImU32 kDim = IM_COL32(150, 150, 150, 255);
const ImU32 kShadow = IM_COL32(0, 0, 0, 200);

class EpisodeLauncherDialog final : public rex::ui::ImGuiDialog {
 public:
  EpisodeLauncherDialog(rex::ui::ImGuiDrawer* drawer, std::function<rex::ui::ImmediateDrawer*()> immediate)
      : ImGuiDialog(drawer), immediate_(std::move(immediate)) {}

  // While asked, and after the choice until the buttons are up (the game's controllers given back in OnDraw).
  bool WantsFrame() const override { return g_asking.load(std::memory_order_relaxed) || blocked_; }

 protected:
  void OnDraw(ImGuiIO& io) override {
    if (!g_asking.load(std::memory_order_relaxed)) {
      if (blocked_ && !AnyButtonDown()) {  // the game gets its controllers once the button that chose is up
        rex::ui::SetGameInputBlocked(false);
        blocked_ = false;
      }
      return;
    }
    if (!blocked_) {
      rex::ui::SetGameInputBlocked(true);
      blocked_ = true;
      ignore_until_up_ = true;  // a button held from before (the logos skipped) is not a choice
      REXLOG_INFO("[episode] launcher shown");
    }
    g_last_draw_ms.store(NowMs());
    LoadPictureOnce();
    if (ignore_until_up_ && !AnyButtonDown())
      ignore_until_up_ = false;
    if (!ignore_until_up_)
      Input(io);

    const float W = io.DisplaySize.x, H = io.DisplaySize.y, s = H / 720.0f;
    ImGui::SetNextWindowPos(ImVec2(0, 0), ImGuiCond_Always);
    ImGui::SetNextWindowSize(io.DisplaySize, ImGuiCond_Always);
    ImGui::SetNextWindowBgAlpha(1.0f);
    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
    ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0.0f);
    ImGui::PushStyleColor(ImGuiCol_WindowBg, IM_COL32(8, 10, 14, 255));
    if (ImGui::Begin("##gta4_episodes", nullptr,
                     ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoSavedSettings |
                         ImGuiWindowFlags_NoNav | ImGuiWindowFlags_NoScrollWithMouse)) {
      ImDrawList* dl = ImGui::GetWindowDrawList();
      if (texture_) {
        dl->AddImage(reinterpret_cast<ImTextureID>(texture_.get()), ImVec2(0, 0), ImVec2(W, H));
      } else {
        // The plain screen: the two titles as text.
        dl->AddRectFilledMultiColor(ImVec2(0, 0), ImVec2(W, H), IM_COL32(28, 34, 44, 255), IM_COL32(28, 34, 44, 255),
                                    IM_COL32(6, 8, 10, 255), IM_COL32(6, 8, 10, 255));
        dl->AddLine(ImVec2(W * 0.5f, H * 0.12f), ImVec2(W * 0.5f, H * 0.70f), IM_COL32(255, 255, 255, 60), 2.0f * s);
        Text(dl, "GRAND THEFT AUTO IV", W * 0.25f, H * 0.36f, 46.0f * s, kWhite);
        Text(dl, "EPISODES FROM", W * 0.75f, H * 0.32f, 32.0f * s, kWhite);
        Text(dl, "LIBERTY CITY", W * 0.75f, H * 0.40f, 46.0f * s, kWhite);
      }
      if (!sub_) {
        Item(dl, "PLAY", W * 0.25f, H * 0.785f, 46.0f * s, sel_ == 0, 0);
        Item(dl, "PLAY", W * 0.75f, H * 0.785f, 46.0f * s, sel_ == 1, 1);
        Item(dl, "QUIT", W * 0.50f, H * 0.875f, 32.0f * s, sel_ == 2, 2);
      } else {
        // Episodes from Liberty City: the two episodes and Back, over the right half.
        const ImVec2 a(W * 0.53f, H * 0.66f), b(W * 0.97f, H * 0.93f);
        dl->AddRectFilled(a, b, IM_COL32(0, 0, 0, 190), 10.0f * s);
        Item(dl, "THE LOST AND DAMNED", W * 0.75f, H * 0.705f, 32.0f * s, sub_sel_ == 0, 10);
        Item(dl, "THE BALLAD OF GAY TONY", W * 0.75f, H * 0.785f, 32.0f * s, sub_sel_ == 1, 11);
        Item(dl, "BACK", W * 0.75f, H * 0.87f, 32.0f * s, sub_sel_ == 2, 12);
      }
    }
    ImGui::End();
    ImGui::PopStyleColor();
    ImGui::PopStyleVar(2);
  }

 private:
  static bool AnyButtonDown() {
    static const ImGuiKey kKeys[] = {ImGuiKey_GamepadFaceDown, ImGuiKey_GamepadFaceRight, ImGuiKey_GamepadFaceUp,
                                     ImGuiKey_GamepadFaceLeft, ImGuiKey_GamepadDpadUp,    ImGuiKey_GamepadDpadDown,
                                     ImGuiKey_GamepadDpadLeft, ImGuiKey_GamepadDpadRight, ImGuiKey_GamepadStart,
                                     ImGuiKey_Enter,           ImGuiKey_Escape};
    for (ImGuiKey k : kKeys)
      if (ImGui::IsKeyDown(k))
        return true;
    return false;
  }
  static bool Pressed(ImGuiKey a, ImGuiKey b = ImGuiKey_None, ImGuiKey c = ImGuiKey_None) {
    return ImGui::IsKeyPressed(a, false) || (b != ImGuiKey_None && ImGui::IsKeyPressed(b, false)) ||
           (c != ImGuiKey_None && ImGui::IsKeyPressed(c, false));
  }

  void Input(ImGuiIO& io) {
    // Confirm and back by the layout, as the game menu (A where the console has it).
    const ImGuiKey confirm = io.ConfigNavSwapGamepadButtons ? ImGuiKey_GamepadFaceRight : ImGuiKey_GamepadFaceDown;
    const ImGuiKey back = io.ConfigNavSwapGamepadButtons ? ImGuiKey_GamepadFaceDown : ImGuiKey_GamepadFaceRight;
    const bool left = Pressed(ImGuiKey_GamepadDpadLeft, ImGuiKey_GamepadLStickLeft, ImGuiKey_LeftArrow);
    const bool right = Pressed(ImGuiKey_GamepadDpadRight, ImGuiKey_GamepadLStickRight, ImGuiKey_RightArrow);
    const bool up = Pressed(ImGuiKey_GamepadDpadUp, ImGuiKey_GamepadLStickUp, ImGuiKey_UpArrow);
    const bool down = Pressed(ImGuiKey_GamepadDpadDown, ImGuiKey_GamepadLStickDown, ImGuiKey_DownArrow);
    const bool ok = Pressed(confirm, ImGuiKey_Enter) || clicked_ >= 0;
    const bool cancel = Pressed(back, ImGuiKey_Escape);
    if (clicked_ >= 0) {  // a touch (last frame's): choose that item
      if (clicked_ < 10)
        sel_ = clicked_;
      else
        sub_sel_ = clicked_ - 10;
    }
    clicked_ = -1;
    if (!sub_) {
      if (left && sel_ != 2) sel_ = 0;
      if (right && sel_ != 2) sel_ = 1;
      if (down) { last_top_ = sel_ == 2 ? last_top_ : sel_; sel_ = 2; }
      if (up && sel_ == 2) sel_ = last_top_;
      if (ok) {
        if (sel_ == 0) Choose(0);
        else if (sel_ == 1) { sub_ = true; sub_sel_ = 0; }
        else Choose(kQuit);
      }
    } else {
      if (up) sub_sel_ = (sub_sel_ + 2) % 3;
      if (down) sub_sel_ = (sub_sel_ + 1) % 3;
      if (cancel || (ok && sub_sel_ == 2)) sub_ = false;
      else if (ok) Choose(sub_sel_ == 0 ? 1 : 2);
    }
  }

  void Choose(int choice) {
    static const char* const kNames[] = {"GTA IV", "The Lost and Damned", "The Ballad of Gay Tony", "Quit"};
    REXLOG_INFO("[episode] chosen: {}", kNames[choice]);
    Answer(choice);
  }

  // Centred bold text with a shadow.
  static void Text(ImDrawList* dl, const char* t, float cx, float cy, float want, ImU32 col) {
    float px = want;
    ImFont* font = PickFont(want, px);
    const float bold = std::max(1.0f, std::round(px * 0.035f));
    ImVec2 size = font->CalcTextSizeA(px, FLT_MAX, 0.0f, t);
    size.x += bold;
    const ImVec2 at(std::round(cx - size.x * 0.5f), std::round(cy - size.y * 0.5f));
    const float sh = std::max(2.0f, std::round(px * 0.06f));
    for (float b = 0.0f; b <= bold; b += 1.0f)
      dl->AddText(font, px, ImVec2(at.x + sh + b, at.y + sh), kShadow, t);
    for (float b = 0.0f; b <= bold; b += 1.0f)
      dl->AddText(font, px, ImVec2(at.x + b, at.y), col, t);
  }

  // A choice: yellow and underlined when chosen; a touch on it chooses it at the next frame.
  void Item(ImDrawList* dl, const char* t, float cx, float cy, float want, bool selected, int id) {
    float px = want;
    ImFont* font = PickFont(want, px);
    const ImVec2 size = font->CalcTextSizeA(px, FLT_MAX, 0.0f, t);
    const ImVec2 a(cx - size.x * 0.5f - px * 0.4f, cy - size.y * 0.5f - px * 0.15f);
    const ImVec2 b(cx + size.x * 0.5f + px * 0.4f, cy + size.y * 0.5f + px * 0.15f);
    if (selected)
      dl->AddRectFilled(a, b, IM_COL32(0, 0, 0, 150), px * 0.2f);
    Text(dl, t, cx, cy, want, selected ? kYellow : kDim);
    if (selected)
      dl->AddRectFilled(ImVec2(cx - size.x * 0.5f, b.y - px * 0.08f), ImVec2(cx + size.x * 0.5f, b.y), kYellow);
    ImGui::SetCursorScreenPos(a);
    ImGui::PushID(id);
    ImGui::InvisibleButton("##item", ImVec2(b.x - a.x, b.y - a.y));
    if (ImGui::IsItemClicked() && !ignore_until_up_)
      clicked_ = id;
    ImGui::PopID();
  }

  void LoadPictureOnce() {
    if (picture_tried_)
      return;
    picture_tried_ = true;
    Picture p;
    rex::ui::ImmediateDrawer* immediate = immediate_ ? immediate_() : nullptr;
    if (!immediate || !ReadPicture(p))
      return;
    texture_ = immediate->CreateTexture(uint32_t(p.width), uint32_t(p.height), rex::ui::ImmediateTextureFilter::kLinear,
                                        false, p.rgba.data());
    if (!texture_)
      REXLOG_WARN("[episode] the picture's texture was not made: the plain screen");
  }

  std::function<rex::ui::ImmediateDrawer*()> immediate_;
  std::unique_ptr<rex::ui::ImmediateTexture> texture_;
  bool picture_tried_ = false;
  bool blocked_ = false;
  bool ignore_until_up_ = false;
  bool sub_ = false;
  int sel_ = 0, sub_sel_ = 0, last_top_ = 0;
  int clicked_ = -1;
};

}  // namespace

void AddEpisodeLauncherFonts(ImFontAtlas* atlas) {
  for (ImFont*& f : g_fonts)
    f = nullptr;
  if (!atlas || !REXCVAR_GET(gta4_episode_launcher))
    return;
#if REX_PLATFORM_SWITCH
  plInitialize(0 /* PlServiceType_User */);
  EpisodePlFontData font{};
  if (plGetSharedFontByType(&font, 0 /* PlSharedFontType_Standard */) != 0 || !font.address || !font.size) {
    REXLOG_WARN("[episode] no shared font: the launcher's text in ImGui's own");
    return;
  }
  static const ImWchar kAscii[] = {0x0020, 0x007E, 0};
  ImFontConfig config;
  config.FontDataOwnedByAtlas = false;  // the system's shared memory
  config.OversampleH = 2;
  config.OversampleV = 1;
  for (int i = 0; i < 4; ++i)
    g_fonts[i] = atlas->AddFontFromMemoryTTF(font.address, int(font.size), kBaked[i], &config, kAscii);
#endif
}

void RegisterEpisodeLauncher(rex::ui::ImGuiDrawer* drawer, std::function<rex::ui::ImmediateDrawer*()> immediate_drawer) {
  if (!REXCVAR_GET(gta4_episode_launcher))
    return;
  drawer->AddDialog(new EpisodeLauncherDialog(drawer, std::move(immediate_drawer)));
}

// sub_82141F00(episode, ...): start an episode (see the top).
REX_EXTERN(__imp__sub_82141F00);
REX_HOOK_RAW(sub_82141F00) {
  static std::atomic<int> calls{0};
  const int n = calls.fetch_add(1);
  const uint32_t episode = ctx.r3.u32;
  if (n < 16)
    REXLOG_INFO("[episode] start {}: episode {} asked (r4 {}, r5 {}, r6 {})", n + 1, episode, ctx.r4.u32, ctx.r5.u32,
                ctx.r6.u32);
  bool fresh = false;
  if (n == 0 && episode == 0 && REXCVAR_GET(gta4_episode_launcher)) {
    const int choice = Ask();
    if (choice == kQuit) {
      REXLOG_INFO("[episode] quit from the launcher");
      std::_Exit(0);
    }
    if (choice == 1 || choice == 2) {
      // The first start is the boot's resume (r4 1: the last GTA IV save loaded after the level, sub_821429E8). An
      // episode is started as the game's own path for a forced episode does at its top (r4 0: no save, r6 1: the
      // subsystems set up again even when the number is the same): its own story from the start, not GTA IV's save.
      ctx.r3.u64 = uint64_t(choice);
      ctx.r4.u64 = 0;
      ctx.r6.u64 = 1;
      fresh = true;
      REXLOG_INFO("[episode] start {}: episode {} instead of 0, as a new start (the launcher)", n + 1, choice);
    }
  }
  __imp__sub_82141F00(ctx, base);
  // B6.2 (2026-12-19, the console: the episode's intro, then the loading screen of the GTA IV save for ever): the boot's
  // caller (sub_82142230, its state 9) goes on to load the save when this returns non-zero (sub_8223F800). An episode
  // started without the save answers 0, so the caller takes its own path for a start with no save loaded
  // (sub_8223CF68, sub_8223DC10(1), the fade-in) and the episode's game begins.
  if (fresh) {
    REXLOG_INFO("[episode] start {}: returned {}, given to the boot as 0 (no save to load)", n + 1, ctx.r3.u32 & 0xFF);
    ctx.r3.u64 = 0;
  }
  if (n < 16)
    REXLOG_INFO("[episode] start {} done: returned {}, current episode {}", n + 1, ctx.r3.u32 & 0xFF,
                LoadGuest(kCurrentEpisode));
}
