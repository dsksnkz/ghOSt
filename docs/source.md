# Source and installation

All code needed by the current ghOSt rail/menus/calendar/Settings is published in this repository. The installer copies the complete `config/quickshell/ghost-bar/` tree, including JavaScript, Python, icons, artwork, fonts and `qmldir`; it does not depend on ignored development files or the previous rice's shell. Generated caches/logs and private local preferences/screenshots are not distributed.

## Layout

- `shell.qml`: native windows, shared focus/dismissal and public IPC entry points.
- `Rail.qml`, `Workspaces.qml`, `WorkspaceWheel.js`: rail controls, two-lobed workspace bridge morphs and workspace projection/input.
- `ScreenshotPreview.qml`, `screenshot.py`: saved screenshot wrapper and the transient rail thumbnail with its action menu.
- `NetworkMenu.qml`, `BluetoothMenu.qml`, `AirPods.qml`, `network.py`, `airpods.py`: Wi-Fi and Bluetooth menus under the top bar icons; `Dismissal.qml` closes open surfaces on an outside click.
- `CalendarWindow.qml`, `CalendarPanel.qml`, `WeatherGlyph.qml`: complete calendar, instrumentation and motion.
- `SettingsWindow.qml`, `SettingsPanel.qml`, `Settings.qml`, `settings_backend.py`: native Settings, navigation, validated actions and persistence.
- `SettingsNavigation.qml`: coalesced, repeated page requests for the native Settings window.
- `MusicBar.qml`: MPRIS transport/progress and bounded playback-indicator animation.
- `OsdState.qml`: volume and brightness level shown in the top bar.
- `UiSounds.qml`, `sounds/`, `scripts/render_ui_sounds.py`: three deterministic original click pops.
- `Notifications.qml`, `notifications.py`: standard-protocol notifications with occupied-owner preservation.
- `Theme.qml`, `G2Surface.qml`, `G2Image.qml`, `Corners.js`: shared geometry/material/font rules.
- `install.sh`, `scripts/install.py`, `scripts/install_picktures.py`: explicit stage/activation, original-preserving recovery, and the optional QuickApps picktures build/update.
- `tests/`, `scripts/verify_*.py`: backend/distribution tests and isolated actual-QML verification.
- `site/`: GitHub Pages screenshots and preview. It is not the desktop runtime.

QML source is expanded with the installed Qt6 formatter instead of compressed one-line controls. Geometry changes use named sizing rules; current row/icon/gap/calendarscale values are inspected at runtime by `verify_spacing.py`. Python backends keep validation and standard system calls separate from the visual layer. Source formatting is not a substitute for behavior tests.

## Readability

Three working rules, drawn from the [Linux coding-style guide](https://www.kernel.org/doc/html/latest/process/coding-style.html):
keep functions focused, name things clearly, and keep control flow shallow.
These are practical project rules, not a claimed canonical set of “Linus' three laws”.
Use each language's normal formatting; explain intent rather than restating code.
Behavior changes require regression tests, not just prettier formatting.

The website separates capture data (`catalogue.mjs`), motion rules (`motion.mjs`)
and rendering (`app.js`). Settings uses one page at a time, with previous/next
controls and a native page selector. Old icon downloads remain available directly,
but are not an additional main website view. Browser animations are labeled
demonstrations; they do not run or control the desktop.

### Checks

```sh
python3 -m unittest discover -s tests -v
node tests/test_launcher.cjs
node tests/test_workspace_wheel.cjs
node tests/test_corners.js
node --test tests/test_site.mjs
git diff --check
```

`test_distribution.py` performs a fresh installation in temporary XDG directories and byte-compares all source/assets without starting ghOSt or editing live config. `python3 scripts/verify_input.py` uses the installed QtTest module inside a separate offscreen Quickshell entry to send actual Qt Escape/pointer events to the same dismissal widgets. This is a widget event test, not a claim of physical compositor input automation. Run native/fixture checks from the change record, never session/power actions to test.

Requirements: Arch/Hyprland, Quickshell with networking/Bluetooth/PipeWire services, Python3/GObject-Gio, Google Sans and JetBrainsMono Nerd Font Mono. Google Sans is the shell, GTK, Hyprland and website typeface; JetBrains Mono remains the terminal typeface. Material Symbols artwork ships with the source. GPU instrumentation uses available system telemetry. Optional tools/services expose honest unavailable states. Weather reads the user's explicit `$XDG_CONFIG_HOME/ghost/weather.json`; installation does not infer a location or overwrite preferences. The existing approved London configuration is unchanged on the owner's laptop.
Qt Multimedia supplies click playback; `brightnessctl` accesses a writable
standard backlight if available. Optional Lua control mappings are in
`config/hypr/ghost-controls.lua`; replacing old bindings is deliberate, not an
automatic install step.

Fresh installation defaults to an isolated stage. `./install.sh --activate` deliberately installs/starts ghOSt and adds only its own integration. Add `--picktures` (or answer yes to the installer prompt) to build the picktures image viewer from [QuickApps](https://github.com/dsksnkz/QuickApps) with Cargo and install its binary, desktop entry and icons; the managed QuickApps checkout lives in `$XDG_DATA_HOME/ghost/quickapps`. `ghost update` updates picktures when it is installed and asks to add it when it is not. It does not silently disable another bar or replace existing shortcuts. The complete independent lock/EQ/terminal/migration backlog remains documented; shipping the current source does not claim those functions finished.

## Native development

The owner's latest instruction is desktop-first: edit the project, snapshot the
exact installed ghOSt files, and hot-reload those changes into the existing ghOSt
profile while building. Do not substitute another preview window/site for the
desktop. The opt-in installer default remains safe for other machines.

`quickshell ipc -i INSTANCE call bar rendering` returns read-only per-screen
calendar renderer, shader status/log, visibility and wave-phase diagnostics. It
does not change preferences or dispatch an action. A bounded sample is
`python3 scripts/measure_shell_cpu.py PID --instance INSTANCE --seconds 8`.
Endpoint-state checks catch obvious open/closed mismatches, not all transient
interaction between endpoints; CPU is one process as a percentage of one core,
not total-system CPU, GPU utilization or an FPS benchmark.
