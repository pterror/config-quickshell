# quickshell config

A desktop shell built on [Quickshell](https://quickshell.org/): bars, a launcher, desktop widgets, notifications, and a lock screen.

## running

```sh
git clone https://github.com/pterror/config-quickshell ~/.config/quickshell
~/.config/quickshell/run
```

`run` checks what is missing, explains what each part is for, and offers to install it before it starts the shell. `run --check` shows the whole list again.

- It has install commands for Arch, Debian, Fedora, NixOS, openSUSE, Ubuntu, and Void, and their relatives. On others, it prints what to install.
- Ubuntu 24.04, Mint 22, and Debian 12 don't work: their Qt is too old for Quickshell.
- On NixOS, Quickshell has to come from this flake's `packages.<system>.default`. The one in nixpkgs lacks Qt Multimedia, which the desktop needs.

It needs X11 or a Wayland compositor with layer-shell. Anywhere else it opens as a regular window.

Don't run another notification daemon or screen locker next to it.

Pictures in `~/.config/wallpapers` become the wallpaper. Terminal apps open in `$TERMINAL`, or in `ghostty`.

Without NetworkManager, Wi-Fi works through iwd, ConnMan, or wpa_supplicant, with the Python packages that `run` lists. wpa_supplicant also needs `busctl` and access to its control socket (`/run/wpa_supplicant`, or set `QUICKSHELL_WPA_CTRL_DIR`).

## autostart

Start `run` from your compositor's configuration:

```lua
-- Hyprland, in hyprland.lua
hl.on("hyprland.start", function() hl.exec_cmd("~/.config/quickshell/run") end)
```

```sh
# Sway and i3
exec ~/.config/quickshell/run
```

## keybinds

The shell doesn't bind any keys itself. Bind these commands in your compositor:

```sh
qs ipc call desktop toggleLauncher
qs ipc call desktop toggleWorkspaces # Hyprland, Sway, and i3
qs ipc call desktop lock
qs ipc call desktop openSettings
qs ipc call desktop openControls # every control there is, to try
qs ipc call desktop toggleDoNotDisturb
```

If the checkout isn't in `~/.config/quickshell`, add `--path /path/to/checkout/shell.qml` after `qs ipc`.

For example, on Sway: `bindsym $mod+space exec qs ipc call desktop toggleLauncher`.

On Hyprland, the shell also handles media and volume keys, in `hyprland.lua`:

```lua
for key, shortcut in pairs({
  XF86AudioRaiseVolume = "audio:volume_up",
  XF86AudioLowerVolume = "audio:volume_down",
  XF86AudioMute = "audio:toggle_mute",
  XF86AudioMicMute = "audio:toggle_mic_mute",
  XF86AudioPlay = "media:play_pause",
  XF86AudioPrev = "media:previous",
  XF86AudioNext = "media:next",
}) do
  hl.bind(key, hl.dsp.global("quickshell:" .. shortcut))
end
hl.bind("SUPER + L", hl.dsp.global("quickshell:wlogout:toggle")) -- log out, suspend, shut down
hl.bind("SUPER + grave", hl.dsp.global("quickshell:info_osd:hold")) -- time zones, while held
```

`io/Shortcuts.qml` lists the rest. On other compositors, bind those keys to `wpctl` and `playerctl`. The shell shows the volume either way.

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

## lock screen

Before you lock for the first time, check that it accepts your password. This doesn't lock anything:

```sh
qs -p lock-preview.qml
```

If the shell dies or freezes while locked, the session stays locked until the shell is restarted, so bind a key that does that. It comes back locked. On Hyprland, in `hyprland.lua`:

```lua
hl.bind("SUPER + CTRL + L", hl.dsp.exec_cmd("~/.config/quickshell/run --restart"), { locked = true })
```

On Sway: `bindsym --locked $mod+Ctrl+l exec ~/.config/quickshell/run --restart`.
