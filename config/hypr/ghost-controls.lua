-- Optional controls for Hyprland's Lua configuration API.
-- Replace matching old bindings; do not append duplicate key combinations.
-- No compositor, monitor, wallpaper, autostart or session settings are changed.
local mod = _G.mainMod or "SUPER"
local home = assert(os.getenv("HOME"), "HOME is required")
local config = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local screenshot = "python3 " .. string.format("%q", config .. "/quickshell/ghost-bar/screenshot.py")

hl.bind(mod .. " + I", hl.dsp.exec_cmd("quickshell ipc -c ghost-bar call bar settings general"))

hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(screenshot .. " region"), { locked = true })
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(screenshot .. " region"), { locked = true })
hl.bind(mod .. " + Print", hl.dsp.exec_cmd(screenshot .. " output active"), { locked = true })
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd(screenshot .. " output active"), { locked = true })

hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%-"), { repeating = true, locked = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+"), { repeating = true, locked = true })

-- Audio OSD follows real PipeWire changes. Brightness requests a read after success.
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%- && quickshell ipc -c ghost-bar call bar osd brightness"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+ && quickshell ipc -c ghost-bar call bar osd brightness"), { locked = true })
