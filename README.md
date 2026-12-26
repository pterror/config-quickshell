# quickshell config

A desktop shell built on [Quickshell](https://quickshell.org/): bars, a launcher, desktop widgets, notifications, and a lock screen.

## running

Install Quickshell 0.3.2 or newer, then run this from a checkout:

```sh
./run
```

It needs X11 or a Wayland compositor with layer-shell. Anywhere else it opens as a regular window.

Some parts need more:

- sound and video: Qt Multimedia
- audio visualizer: Cava
- 3D wallpaper: Qt Quick 3D
- editing network profiles: `nm-connection-editor`
- hidden networks, hotspots, and Bluetooth PIN prompts: Python 3 with `dbus-python` and PyGObject
- Wi-Fi without NetworkManager: the same for iwd and ConnMan. wpa_supplicant needs Python 3, `busctl`, and access to its control socket (`/run/wpa_supplicant`, or set `QUICKSHELL_WPA_CTRL_DIR`).

Don't run another notification daemon or screen locker next to it.

## keybinds

Bind these in your compositor:

```sh
qs ipc call desktop toggleLauncher
qs ipc call desktop toggleWorkspaces # Hyprland, Sway, and i3
qs ipc call desktop lock
```

Alt+Tab switches windows on Hyprland only. It takes these binds, in `hyprland.lua`:

```lua
hl.bind("ALT + Tab", hl.dsp.global("quickshell:window_switcher:next"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.global("quickshell:window_switcher:previous"))
hl.bind("ALT + Escape", hl.dsp.global("quickshell:window_switcher:cancel"), { non_consuming = true })
-- Key codes, for the left and right Alt: a bind by name doesn't fire while Tab is still down.
for _, key in ipairs({ "code:64", "code:108" }) do
  hl.bind("ALT + " .. key, hl.dsp.global("quickshell:window_switcher:accept"), {
    release = true, transparent = true, non_consuming = true, ignore_mods = true,
  })
end
```

If the checkout isn't in `~/.config/quickshell`, add `--path /path/to/checkout/shell.qml` after `qs ipc`.

## lock screen

Before you lock for the first time, check that it accepts your password. This doesn't lock anything:

```sh
qs -p lock-preview.qml
```

If the shell dies or freezes while locked, the session stays locked until the shell is restarted, so bind a key that does that. On Hyprland, in `hyprland.lua`:

```lua
hl.bind("SUPER + CTRL + L", hl.dsp.exec_cmd("pkill -KILL -f '^quickshell'; quickshell"), { locked = true })
```
