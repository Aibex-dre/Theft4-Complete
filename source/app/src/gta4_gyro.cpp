// theft4-tu8 (2026-12-13, the user: gyro "A" - aiming only - with a menu setting Off / While aiming / Always):
// gyro aiming for GTA IV. The Switch's motion sensor (libnx six-axis) is turned into right-stick movement and added
// to the pad state the game reads (XamInputGetState, through the SDK's g_after_input_state, gears-nx's slot).
//   gta4_gyro_mode         0 off, 1 while aiming (ZL / LT held, the default), 2 always. Live.
//   gta4_gyro_sensitivity  percent, 100 = the base scale. Live.
//   gta4_gyro_invert_x / gta4_gyro_invert_y   flip a direction. Live.
//   gta4_gyro_yaw_axis / gta4_gyro_pitch_axis 0 x, 1 y, 2 z of the sensor's angular velocity (handheld: first test).
//   gta4_gyro_min_output   stick units added to any gyro movement, past the game's stick dead zone. Live.
//   gta4_gyro_log          a line per second while the gyro acts (axes for the first test). Live.
// Menu rows (Settings, under the Xbox layout row): mode, sensitivity, invert vertical; then gta4_tu8_options.cpp's. English text (no table ids).
#include <rex/cvar.h>
#include <rex/input/input.h>
#include <rex/logging.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

#include "game_menu.h"

#if REX_PLATFORM_SWITCH
#include <switch.h>
#endif

REXCVAR_DEFINE_INT32(gta4_gyro_mode, 1, "Input",
                     "Gyro aiming: 0 off, 1 while aiming (ZL held), 2 always. Live")
    .range(0, 2);
REXCVAR_DEFINE_INT32(gta4_gyro_sensitivity, 100, "Input", "Gyro sensitivity in percent (100 = base). Live")
    .range(10, 500);
REXCVAR_DEFINE_BOOL(gta4_gyro_invert_x, false, "Input", "Gyro: flip left/right. Live");
REXCVAR_DEFINE_BOOL(gta4_gyro_invert_y, false, "Input", "Gyro: flip up/down. Live");
REXCVAR_DEFINE_INT32(gta4_gyro_yaw_axis, 1, "Input", "Gyro: sensor axis for left/right (0 x, 1 y, 2 z). Live")
    .range(0, 2);
REXCVAR_DEFINE_INT32(gta4_gyro_pitch_axis, 0, "Input", "Gyro: sensor axis for up/down (0 x, 1 y, 2 z). Live")
    .range(0, 2);
REXCVAR_DEFINE_INT32(gta4_gyro_min_output, 4000, "Input",
                     "Gyro: stick units added to any gyro movement, past the game's dead zone (0 none). Live")
    .range(0, 20000);
REXCVAR_DEFINE_BOOL(gta4_gyro_log, false, "Input", "Gyro: a log line per second while it acts. Live");

namespace rex::kernel::xam {
extern void (*g_after_input_state)(uint32_t user, void* state);
}

namespace {

#if REX_PLATFORM_SWITCH
// Handheld (1 handle), player 1 Pro Controller (1), player 1 Joy-Con pair (2: left, right).
HidSixAxisSensorHandle g_handheld[1];
HidSixAxisSensorHandle g_fullkey[1];
HidSixAxisSensorHandle g_joydual[2];
bool g_started = false;

void StartSensors() {
  if (g_started)
    return;
  g_started = true;
  Result rc = hidGetSixAxisSensorHandles(g_handheld, 1, HidNpadIdType_Handheld, HidNpadStyleTag_NpadHandheld);
  if (R_SUCCEEDED(rc))
    hidStartSixAxisSensor(g_handheld[0]);
  rc = hidGetSixAxisSensorHandles(g_fullkey, 1, HidNpadIdType_No1, HidNpadStyleTag_NpadFullKey);
  if (R_SUCCEEDED(rc))
    hidStartSixAxisSensor(g_fullkey[0]);
  rc = hidGetSixAxisSensorHandles(g_joydual, 2, HidNpadIdType_No1, HidNpadStyleTag_NpadJoyDual);
  if (R_SUCCEEDED(rc)) {
    hidStartSixAxisSensor(g_joydual[0]);
    hidStartSixAxisSensor(g_joydual[1]);
  }
  REXLOG_INFO("[gyro] six-axis sensors started (mode {})", REXCVAR_GET(gta4_gyro_mode));
}

// Angular velocity (revolutions per second) of the controller player 1 holds; false: none.
bool ReadGyro(float out[3]) {
  HidSixAxisSensorState st{};
  size_t n = 0;
  if (hidGetNpadStyleSet(HidNpadIdType_Handheld) & HidNpadStyleTag_NpadHandheld) {
    n = hidGetSixAxisSensorStates(g_handheld[0], &st, 1);
  } else {
    const uint32_t style = hidGetNpadStyleSet(HidNpadIdType_No1);
    if (style & HidNpadStyleTag_NpadFullKey)
      n = hidGetSixAxisSensorStates(g_fullkey[0], &st, 1);
    else if (style & HidNpadStyleTag_NpadJoyDual)
      n = hidGetSixAxisSensorStates(g_joydual[1], &st, 1);  // the right Joy-Con: the aiming hand
  }
  if (n == 0)
    return false;
  out[0] = st.angular_velocity.x;
  out[1] = st.angular_velocity.y;
  out[2] = st.angular_velocity.z;
  return true;
}
#endif

int16_t AddToStick(int16_t stick, float add) {
  if (add == 0.0f)
    return stick;
  const float m = float(REXCVAR_GET(gta4_gyro_min_output));
  const float v = float(stick) + (add > 0.0f ? add + m : add - m);
  return int16_t(std::clamp(v, -32767.0f, 32767.0f));
}

void AfterInputState(uint32_t user, void* state) {
#if REX_PLATFORM_SWITCH
  const int mode = REXCVAR_GET(gta4_gyro_mode);
  if (user != 0 || mode == 0 || !state)
    return;
  StartSensors();
  auto* s = static_cast<rex::input::X_INPUT_STATE*>(state);
  auto& pad = s->gamepad;
  const bool aiming = pad.left_trigger > 30;
  if (mode == 1 && !aiming)
    return;
  float w[3];
  if (!ReadGyro(w))
    return;
  // 1 revolution per second = 64000 stick units at 100 % (a quarter turn a second: about half the stick).
  const float scale = 64000.0f * float(REXCVAR_GET(gta4_gyro_sensitivity)) / 100.0f;
  constexpr float kNoise = 0.005f;  // under 1.8 degrees a second: the hand's tremor, dropped
  float yaw = w[std::clamp(REXCVAR_GET(gta4_gyro_yaw_axis), 0, 2)];
  float pitch = w[std::clamp(REXCVAR_GET(gta4_gyro_pitch_axis), 0, 2)];
  if (std::fabs(yaw) < kNoise)
    yaw = 0.0f;
  if (std::fabs(pitch) < kNoise)
    pitch = 0.0f;
  // Turning the console left (a positive yaw by the right-hand rule) moves the aim left: a negative stick x.
  float dx = -yaw * scale;
  float dy = pitch * scale;
  if (REXCVAR_GET(gta4_gyro_invert_x))
    dx = -dx;
  if (REXCVAR_GET(gta4_gyro_invert_y))
    dy = -dy;
  pad.thumb_rx = AddToStick(int16_t(pad.thumb_rx), dx);
  pad.thumb_ry = AddToStick(int16_t(pad.thumb_ry), dy);
  if (REXCVAR_GET(gta4_gyro_log)) {
    static std::atomic<int64_t> last{0};
    const int64_t now = std::chrono::duration_cast<std::chrono::milliseconds>(
                            std::chrono::steady_clock::now().time_since_epoch())
                            .count();
    if (now - last.load(std::memory_order_relaxed) >= 1000) {
      last.store(now, std::memory_order_relaxed);
      REXLOG_INFO("[gyro] w x={:.3f} y={:.3f} z={:.3f} -> rx={} ry={} (aiming {})", w[0], w[1], w[2],
                  int(int16_t(pad.thumb_rx)), int(int16_t(pad.thumb_ry)), aiming);
    }
  }
#else
  (void)user;
  (void)state;
#endif
}

using blur::GameMenuDialog;
}  // namespace

namespace theft4_tu8 {
void AddOptionRows(std::vector<blur::GameMenuDialog::Setting>& rows);
}  // namespace theft4_tu8

namespace {


GameMenuDialog::Setting Row(const char* label, const char* key, std::vector<GameMenuDialog::Choice> choices, int def,
                            const char* help) {
  GameMenuDialog::Setting x;
  x.label = label;
  x.key = key;
  x.choices = std::move(choices);
  x.default_choice = def;
  x.help = help;
  x.always_in_file = true;
  return x;
}

void GyroRows(std::vector<GameMenuDialog::Setting>& s, int /*language_row*/, const std::string& /*file*/) {
  std::vector<GameMenuDialog::Setting> rows;
  rows.push_back(Row("Gyro aiming", "gta4_gyro_mode",
                     {{"Off", "0", "0"}, {"While aiming (ZL)", "1", "1"}, {"Always", "2", "2"}}, 1,
                     "Move the console (or the right Joy-Con / Pro Controller) to aim. While aiming: only with ZL held."));
  std::vector<GameMenuDialog::Choice> sens;
  int def = 0;
  for (int p : {25, 50, 75, 100, 125, 150, 200, 250, 300}) {
    if (p == 100)
      def = int(sens.size());
    sens.push_back({std::to_string(p) + " %", std::to_string(p), std::to_string(p)});
  }
  rows.push_back(Row("Gyro sensitivity", "gta4_gyro_sensitivity", std::move(sens), def,
                     "How far the aim moves for a turn of the console. 100 % is the base."));
  rows.push_back(Row("Gyro invert vertical", "gta4_gyro_invert_y", {{"Off", "false", "false"}, {"On", "true", "true"}},
                     0, "Flips up and down for the gyro only."));
  theft4_tu8::AddOptionRows(rows);  // gta4_tu8_options.cpp (Phase A5): the LOD rows after the gyro rows
  auto at = s.end();
  for (auto it = s.begin(); it != s.end(); ++it)
    if (it->key == "input_xbox_layout") {
      at = it + 1;
      break;
    }
  s.insert(at, std::make_move_iterator(rows.begin()), std::make_move_iterator(rows.end()));
}

const bool g_registered = [] {
  rex::kernel::xam::g_after_input_state = &AfterInputState;
  blur::SetGameMenuRows(&GyroRows);
  return true;
}();

}  // namespace
