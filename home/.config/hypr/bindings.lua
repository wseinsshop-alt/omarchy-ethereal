-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })
o.rebind("SUPER + SHIFT + A", "ChatGPT", { launch = "@@HOME@@/.local/bin/launch-chatgpt-app" })

-- Ignore repeated presses while selecting. Keep clipboard + preview local to this shortcut.
o.rebind("SUPER + SHIFT + S", "Снимок области, окна или экрана",
  [[flock -n -o -E 0 "$XDG_RUNTIME_DIR/win-shift-s.lock" env XDG_CONFIG_HOME="$HOME/.config/hypr/screenshot" omasnap smart]])


o.rebind("SUPER + Q", "Force kill active process", hl.dsp.window.kill())
o.rebind("ALT + F4", "Minimize window to the dock", "omarchy-hyprland-window-minimize")
o.bind("SUPER + Alt_L", "Minimize window to the dock", "omarchy-hyprland-window-minimize", { release = true })
o.bind("ALT + Super_L", "Minimize window to the dock", "omarchy-hyprland-window-minimize", { release = true })

o.bind("SUPER + bracketleft", "CMatrix", "ghostty --fullscreen --class=matrix-rain --window-padding-x=0 --window-padding-y=0 --background=000000 --background-opacity=1.0 -e @@HOME@@/.local/bin/matrix-full")

-- Use the panel's output range, falling back to Omarchy if the widget is unavailable.
local function bindOutputVolume(keys, description, delta)
  o.rebind(keys, description, "omarchy-shell arch.audio step " .. delta ..
    " || omarchy-audio-output-volume " .. delta, { locked = true, repeating = true })
end
bindOutputVolume("XF86AudioRaiseVolume", "Volume up", "+5")
bindOutputVolume("XF86AudioLowerVolume", "Volume down", "-5")
bindOutputVolume("ALT + XF86AudioRaiseVolume", "Volume up precise", "+1")
bindOutputVolume("ALT + XF86AudioLowerVolume", "Volume down precise", "-1")
