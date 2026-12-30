# Editing ghOSt

The editable shell source is in `config/quickshell/ghost-bar/`. Installed copies
under `~/.config/quickshell/ghost-bar/` are deployment output; make durable edits
in the repository, verify them, then copy only the affected files.

## Main responsibilities

`Theme.qml` owns the current UI family and emphasis-weight tokens. The Google Sans
desktop trial uses `scripts/desktop_font_trial.py` for opt-in local desktop
defaults and guarded restore; it does not modify terminal/code fonts.

Portable Hyprland integration snippets live in `config/hypr/ghost-*.lua`.
[Integration guide](hyprland.md) explains optional modules and duplicate-binding
avoidance. The historical `config/hypr/hyprland.lua` is not a deployment template.

| Area | Files | Responsibility |
| --- | --- | --- |
| Entry and routing | `shell.qml`, `Desk.qml`, `Panel.qml`, `PanelContent.qml` | Native windows, shared desktop state, panel placement and page routing |
| Launcher | `Launcher.qml`, `LauncherSearch.js` | UI/input/scrolling; separately testable catalogue ranking and command arguments |
| Introduction | `IntroWindow.qml`, `IntroPanel.qml`, `IntroTopics.js` | Floating window, local searchable guides, recommendations and explicit Settings/panel links |
| Level display | `OsdState.qml`, `Rail.qml` | Volume and brightness level shown in the top bar in place of the clock |
| Popup entrance | `Panel.qml`, `PanelContent.qml`, `PanelMotion.js` | Native launcher slides at full size below the rail; other popup transforms remain separate |
| Settings navigation | `SettingsNavigation.js` | Stable page IDs, names, icons, grouping and pure layout calculations |
| Settings pages | `SettingsPanel.qml`, `Settings.qml`, `settings_backend.py` | Page controls, bounded state refresh, and explicit system actions; Shell owns workspace style and top-bar behavior, Appearance owns scale, motion and wallpaper links, Sound offers off, combined virtual-output and mirrored-loopback multi-device playback through `pactl`, and Notifications is intentionally absent pending replacement |
| Wallpaper browsing | `WallpaperPicker.qml` | Dark image/folder browser, bounded thumbnails and selection preview; only confirmation emits an apply request |
| Calendar/menus/rail | `CalendarPanel.qml`, `CalendarWindow.qml`, `SoundPanel.qml`, `NetworkMenu.qml`, `BluetoothMenu.qml`, `Rail.qml` | Their corresponding surfaces; shared icons and corner components stay separate |
| Clipboard and toggles | `ClipboardPanel.qml`, `SettingsToggle.qml`, `MenuToggle.qml`, `toggle-preview.qml` | Smaller full-size clipboard window and footer hints; shared rotating square toggles with a clickable preview |
| Calendar systems | `CalendarPanel.qml`, `metrics.py` | Middle column: Wi-Fi, Bluetooth and battery service rows, then memory, storage and CPU meters with captions |
| Calendar sound | `SoundPanel.qml`, `PanelContent.qml` | Calendar right column and standalone sound popup: PipeWire output/microphone levels, mute keys, device cycling, EasyEffects bypass/preset control, plus mixer and Settings links in the popup, with a fixture mode for previews |
| Rail hover | `HoverPlate.qml`, `Rail.qml` | Flat macOS-style hover plate on the right-hand keys: one spring for fade and scale, a press squash, and a plate that stays lit while its panel is open |
| Desktop indicator | `Workspaces.qml`, `WorkspaceWheel.js` | Rail desktop counter in both styles; the ring, projection and two-lobed bridge geometry stay in the JS module |
| Screenshot preview | `ScreenshotPreview.qml`, `screenshot.py`, `Desk.qml`, `Rail.qml` | Saves captures, announces saved paths to the rail, and shows the transient thumbnail with open/crop/delete actions |
| Lock | `lock.qml`, `lock/` | Session lock/authentication ownership separated from visual scene components |
| SDDM theme | `config/sddm/ghost/` | Standalone login greeter, not installed by ghOSt; see [sddm.md](sddm.md) |

In `Launcher.qml`, row geometry and motion values are named once near the top.
`move()` selects a row; `scrollTargetForIndex()` computes the viewport target;
`resetSelection()` handles reset behavior; process dispatch stays in `launch()`.
Do not change animation timing as a substitute for optimizing computation.

In Settings, preserve both category order and navigation group order: they are
intentionally not identical. `SettingsNavigation.js` does not query services,
change settings, or mutate category objects when calculating row positions.

## Verify without touching the desktop

Run from the repository root:

```sh
node tests/test_launcher.cjs
node tests/test_settings_navigation.cjs
QT_QUICK_BACKEND=software python3 scripts/verify_launcher_commands.py
QT_QUICK_BACKEND=software python3 scripts/verify_input.py
QT_QUICK_BACKEND=software python3 scripts/verify_surface_compile.py
python3 scripts/verify_wallpaper_picker.py
python3 scripts/verify_launcher_motion.py
python3 scripts/verify_workspace_pills.py
QT_QUICK_BACKEND=software python3 scripts/verify_screenshot.py
python3 scripts/verify_rail_hover.py
python3 scripts/verify_calendar_system.py
python3 scripts/verify_calendar_sound.py
python3 scripts/verify_audio_panel.py
python3 scripts/verify_network_menu.py
python3 scripts/verify_sddm_theme.py
```

The launcher verification uses preview mode: it does not execute typed commands
or launch applications. Pure Node tests cover logic; Qt tests cover actual input,
selection animation, geometry and integration. Neither alone replaces native
visual verification where a rendering/backend change is involved.

## Generated and private files

SVG artwork is editable text. Recordings, fonts, audio and raster images are
assets rather than application source.

Do not commit local preferences, nearby Wi-Fi names, notification history,
private media titles, or the recovery snapshots under `.local/backups/`.
