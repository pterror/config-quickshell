# quickshell config

## getting started

Install Quickshell 0.3.2 or newer from your distribution. From a checkout in your graphical session, run:

```sh
./run
```

The launcher creates `Config.qml` and `shell.qml` from the examples if they're missing. It uses desktop panels on X11 and on Wayland compositors that advertise layer-shell. Other sessions, and failures to load the desktop preset, open a regular window with search, the system tray, network, Bluetooth, and audio controls. Use `./run --window` to choose the window explicitly or `./run --desktop` to force the desktop panels.

The desktop preset uses Qt Multimedia for its sound and video widgets, and Cava for the audio visualizer. The 3D wallpaper uses Qt Quick 3D and a local `models3d/BitterMajesty.qml` scene when available. A fresh checkout uses your configured wallpaper folder or a bundled background.

### keybinds (optional)

In desktop mode, use your compositor's keybinding configuration to run `qs ipc call desktop toggleLauncher`. Hyprland, Sway, and i3 can also call `qs ipc call desktop toggleWorkspaces`. For example, on Sway:

```ini
bindsym $mod+space exec qs ipc call desktop toggleLauncher
bindsym $mod+Tab exec qs ipc call desktop toggleWorkspaces
```

For a checkout outside Quickshell's default config directory, include `--path /path/to/checkout/shell.qml` after `qs ipc`.

### notifications

The desktop preset is a notification server, so don't run another one such as Dunst or Mako next to it. Whichever starts first gets the notifications. If the other one quits, the shell takes over.

Popups appear on the focused screen and wait while the pointer is on them. Critical ones stay until you dismiss them. Click a popup to open what it is about, if its app supports that.

Add the **Notifications** widget to see the history and to turn on do not disturb, which holds back popups except critical ones. `qs ipc call desktop toggleDoNotDisturb` and the Hyprland global shortcut `quickshell:notifications:toggle_do_not_disturb` switch it too. The history keeps the last 200 notifications in `data/notifications.json`. `notifications` in `config.json` can change that limit and how long popups stay.

### settings

Search for “settings” in the launcher, press Ctrl+, in it, or run `qs ipc call desktop openSettings` to open the settings window. Changes apply and save as you make them. A dot marks each setting you've changed, and **Reset** returns it to its default. Settings of a single widget are on the widget itself. On Hyprland, you can bind the `settings:open` global shortcut:

```ini
bind = SUPER, comma, global, quickshell:settings:open
```

`config.json` holds only the settings you've chosen. Edits to it apply right away, and removing a key returns that setting to its default. `config/ConfigBase.qml` lists the settings and their defaults, and `widget/settings/SettingsCatalog.qml` describes the ones in the window.

### lock screen

The desktop preset locks the screen itself, so don't run another screen locker next to it. It locks from the logout menu, with `loginctl lock-session`, before sleep, with `qs ipc call desktop lock`, and with the Hyprland global shortcut `quickshell:session:lock`. Only the password unlocks it, through the PAM service `login`. `loginctl unlock-session` doesn't, because any program you run could call it.

`lock.input` can name a QML file to use in place of the password field, such as a game. `window/LockScreen.qml` explains what such a file needs. Typing the password and pressing Enter works whatever that file does, and Escape brings up the password field. `lock.win` decides whether winning a game unlocks or brings up the password field.

`qs -p lock-preview.qml` shows the lock screen in a window without locking anything. Use it to try a game, or to check that your password is accepted before you lock for the first time.

If the shell dies while the screen is locked, the compositor keeps the session locked, and the shell locks again when it starts. Quickshell restarts itself after a crash, but not if it ran for less than 10 seconds or was killed. A key that restarts it also helps if it freezes, and it is safe because the shell comes back locked, without your `lock.input` file. On Hyprland, in `hyprland.lua`:

```lua
hl.bind("SUPER + CTRL + L", hl.dsp.exec_cmd("pkill -KILL -f '^quickshell'; quickshell"), { locked = true })
```

### network and Bluetooth

Click the network icon next to the traffic counters on the Pterror bottom bar or open **Network** in window mode. The panel lists Wi-Fi adapters and access points. It can join open and personal networks and disconnect or forget saved connections. Under NetworkManager, **Profiles** shows saved Wi-Fi, Ethernet, VPN, and WireGuard connections, including profiles outside Wi-Fi range. Profiles and NetworkManager connection details use `nmcli`. Install `nm-connection-editor` for editing profiles and configuring enterprise authentication. Hidden-network and hotspot setup requires Python 3 with `dbus-python`.

NetworkManager uses Quickshell’s networking module, including when NetworkManager uses iwd or wpa_supplicant internally. Standalone iwd and ConnMan use their D-Bus interfaces. Standalone wpa_supplicant uses its local control socket, normally `/run/wpa_supplicant` or the directory specified by `QUICKSHELL_WPA_CTRL_DIR`. The shell user needs access to that socket. Saving profiles requires the supplicant to permit updates. Standalone wpa_supplicant handles Wi-Fi association and uses your system’s existing IP configuration.

Next to audio on the Pterror bottom bar, Bluetooth shows device icons and battery meters for connected Bluetooth devices that report a level. Hover over an icon for the device name. Click the Bluetooth indicator or a device to open BlueZ controls for discovery, pairing, power, connections, and device settings. These controls are also available from **Bluetooth** in window mode.

For in-panel Bluetooth PIN/passkey prompts and standalone iwd or ConnMan, install Python 3, `dbus-python`, and PyGObject in the environment that launches Quickshell. An existing BlueZ pairing agent can handle pairing when the in-panel agent is unavailable. Standalone wpa_supplicant uses Python 3 and `busctl`, with `rfkill` for supported radio toggles. The development shell includes those Python packages for local development.

### controls

Anything the shell lets you set can be set with a control of your choice, such as a hand crank for the volume. Choose the volume and microphone controls in the settings window, or add the **Control** widget and pick what it does.

`controls.desktop` in `config.json` puts controls on the desktop. This gives the wallpaper four cranks:

```json
{
  "controls": {
    "desktop": [
      { "control": "HandCrank", "drives": "WallpaperRotation", "x": 16, "y": 48 },
      { "control": "HandCrank", "drives": "WallpaperZoom", "x": 16, "y": 180 },
      { "control": "HandCrank", "drives": "WallpaperX", "x": 16, "y": 312 },
      { "control": "HandCrank", "drives": "WallpaperY", "x": 16, "y": 444 }
    ]
  }
}
```

They work with pictures, the 3D scene, and the hand-cranked video. Each screen keeps its own rotation, zoom, and position after a restart.

To try every control without driving anything, search for “controls” in the launcher, or run `qs -p ~/.config/quickshell/controls.qml`. To add one, see [control/README.md](control/README.md).

### wallpaper hand crank

Set `crankableImage.enabled` to `true` in `config.json` to use an image from your configured wallpaper folder. Drag the handle near the upper-left corner of each screen in a circle to rotate that screen’s wallpaper continuously. To add a travel stop, set `crankableImage.minimumAngle` or `crankableImage.maximumAngle` in degrees, measured clockwise. Omit a limit or set it to `null` for unlimited travel in that direction. Set `crankableImage.control` to use another control than the crank.

Set `crankableImage.showCrank` to `false` to hide the handle and keep the current angle. Set it back to `true` to make more adjustments.

### hand-cranked video

Set `crankableVideo.enabled` to `true` in `config.json` to switch the wallpaper to a muted, looping video. It uses the bundled Among Us clip by default. Set `crankableVideo.source` to a `file:///` URL to use another clip.

Drag the handle near the upper-left corner in either direction. Each full turn adds three seconds of playback, up to nine seconds stored. When the power runs out, the video holds its frame until you turn the crank again.

Adjust `chargeSecondsPerTurn` and `capacitySeconds` under `crankableVideo` to change how quickly the crank charges and how much playback time it can store. Set `muted` to `false` for audio.

Set `crankableVideo.effectsSource` to `preset/pterror/CrankVideoEffects.qml` to try an example that flickers as soon as you move the handle and dims briefly when the remaining power drops below 25%. Both effects get stronger as power drops. Leave `effectsSource` empty for video alone.

Point `effectsSource` to your own QML file to choose and combine effects and triggers. Use a path relative to the Quickshell config directory, an absolute path, or a `file:///` URL. The root `Item` declares `required property QtObject video`. Use `video.power.fraction` or `video.power.remainingSeconds` in any binding. `video.crankMoved(deltaDegrees)` reports signed movement on each drag update. `DimmingPulse` and `BrightnessFlicker` each accept a `strength` binding and a `trigger()` call from any QML handler, including a timer, key handler, or power threshold.

### launcher

Open search and your saved widgets together with **Super+Space** in the pterror Hyprland config. The results panel expands as you type. Hover over a card to reveal its controls. Drag a card to move it, an edge to resize it, or a corner to scale everything in it. Open **Add widgets** to search the catalog, including media controls, volume controls, and a CPU and memory monitor.

Double-click a widget to edit it, or right-click it and choose **Edit**. Its controls stop working until you press Escape or **Done**, and clicking a part selects it, with a toolbar to change its color and size. Theme colors keep following the theme. Delete, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+D, the arrow keys, and Shift+click work on widgets and on a clock's fields. Ctrl+Z undoes any change to a widget, and deleting a note or event. Ctrl+Shift+Z and Ctrl+Y redo.

Double-click a line of a clock to type what it shows, such as `hh:mm:ss`, `London hh:mm`, or `ddd d MMM`. A run of letters stays a word unless all of it is a [format code](https://doc.qt.io/qt-6/qml-qtqml-qt.html#formatDateTime-method), and text in single quotes is always shown as it is. `t` to `tttt` show the time zone. Enter or Escape finishes, and Shift+Enter starts another line. The **+** on a clock adds a line. While editing, drag a field to another place in a line, to another line, or anywhere else in the clock. Changes save automatically. Add a clock for each zone you want to see.

- Simplify whole-number ratios with `1920:1080`, or solve a proportion with `16:9 = 1920:?`. Proportions accept positive whole numbers and decimals. Press Enter on a ratio result to copy it.
- Convert units with queries like `5'11" in cm`, `32 °F to °C`, or `180° to rad`.
- Convert currency with uppercase codes, for example `100 USD to AUD`. Frankfurter receives the two currency codes and provides a dated reference rate. The launcher applies the amount locally.
- Use `weather <city>` for current conditions and today's range, or `location <city>` for the location name and coordinates. Both use [wttr.in](https://wttr.in/). With no city in the query, the launcher uses your saved city or lets wttr.in estimate your location from your public IP.
- Use `$AAPL` or `stock AAPL` for a quote. Add a [Twelve Data](https://twelvedata.com/) API key in Settings to show the price, change, and timestamp in the launcher. The key is saved in the local `config.json`. Enter on the result opens Yahoo Finance.
- Type a hostname such as `example.com` and select it to open it over HTTPS. The launcher checks hostname syntax and the suffix against the bundled IANA snapshot. It accepts ASCII labels, including Punycode. A word such as `instagram` can also suggest `instagr.am` after the other results. The launcher lists every one-dot split that has a valid hostname and an IANA-listed suffix.
- Search for installed games from Steam, itch.io, Lutris, or Heroic. Use `games` to search every enabled library, or use `steam`, `itch`, `lutris`, or `heroic` to narrow the search. Each manager has its own toggle and local snapshot, which refreshes in the background. Results launch through the matching client.
- Use `web`, `ddg`, `google`, or `brave` and press Enter to open results in your browser. Choose the engine for `web` in the settings window. The default is DuckDuckGo.
- Use `pkg` to choose an available package source. Direct prefixes include `nix`, `flatpak`, `apt`, `pacman`, `dnf`, `zypper`, `apk`, `portage`, `xbps`, `slackpkg`, `eopkg`, `guix`, `urpmi`, and `snap`. Press Enter to start the lookup. The launcher keeps the results open and caches them for five minutes. Press Enter on a package to copy its reference or app ID. Slackware search reads the local Slackpkg index at `/var/lib/slackpkg/CHECKSUMS.md5`. Choose another index file in the settings window if Slackpkg uses a different cache directory.
- Type a file or folder name in the main search box. File matches join the results after three characters. The **Launcher** section of the settings window controls the search folders, depth, and visibility of hidden entries. Depth 0 searches one level and depth -1 removes the depth cap. Each scan still has a time and entry budget and returns up to 30 matches. The default scope is home’s top level plus Desktop, Documents, and Downloads.

Use the gear or Ctrl+, in the launcher to switch providers on or off. The provider toggles are also available under `launcher` in `config.json`.

```json
{
  "launcher": {
    "applications": true,
    "windows": true,
    "steamGames": true,
    "itchGames": true,
    "files": true,
    "calculator": true,
    "ratios": true,
    "unitConversions": true,
    "currencyConversions": true,
    "stockLinks": true,
    "domainLinks": true,
    "domainSuggestions": true,
    "weather": true
  }
}
```

Refresh `data/iana-tlds.txt` from the [IANA TLD list](https://data.iana.org/TLD/tlds-alpha-by-domain.txt).

To add a provider that returns results from a query, put a `*SearchProvider.qml` file in `io/search/providers/`. Extend `LauncherSearchProvider`, declare its `settingKey` and `settingsLabel`, and implement `search(query)`. The launcher discovers the file and creates its toggle in Settings. Providers are enabled by default unless they set `enabledByDefault: false`.
