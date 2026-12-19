// theft4-tu8 (2026-12-19, B6): the episode launcher (gta4_episode_launcher.cpp).
#pragma once

#include <functional>

struct ImFontAtlas;

namespace rex::ui {
class ImGuiDrawer;
class ImmediateDrawer;
}  // namespace rex::ui

// From RenutApp::OnCreateDialogs: the full-screen choice GTA IV / The Lost and Damned / The Ballad of Gay Tony, drawn
// only while the game waits for it (the first start of an episode after boot).
void RegisterEpisodeLauncher(rex::ui::ImGuiDrawer* drawer, std::function<rex::ui::ImmediateDrawer*()> immediate_drawer);

// From RenutApp::OnConfigureFonts: the launcher's text in the console's shared font, baked at its sizes.
void AddEpisodeLauncherFonts(ImFontAtlas* atlas);
