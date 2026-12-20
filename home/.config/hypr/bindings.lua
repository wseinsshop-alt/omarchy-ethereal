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

o.bind("SUPER + SHIFT + S", "Снимок области", "omarchy capture screenshot region copy")


o.rebind("SUPER + Q", "Quit application", "@@HOME@@/.local/bin/omarchy-user-quit")
o.rebind("ALT + F4", "Force kill active process", hl.dsp.window.kill())
o.bind("SUPER + Alt_L", "Minimize window to the dock", "omarchy-hyprland-window-minimize", { release = true })
o.bind("ALT + Super_L", "Minimize window to the dock", "omarchy-hyprland-window-minimize", { release = true })

o.bind("SUPER + bracketleft", "CMatrix", "foot -F -a matrix-rain -o pad=0x0 -o scrollback.lines=0 -o colors-dark.background=000000 -o colors-dark.alpha=1.0 -o colors-dark.regular2=00bb32 -o colors-dark.bright2=00ff41 @@HOME@@/.local/bin/matrix-full")
