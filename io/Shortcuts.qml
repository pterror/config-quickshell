pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import qs

Singleton {
	property bool launcherVisible: false

	Connections {
		target: SettingsControl
		function onRequested() { launcherVisible = false }
	}

	IpcHandler {
		target: "desktop"
		function toggleLauncher(): void { launcherVisible = !launcherVisible }
		function openSettings(): void { SettingsControl.show() }
		function openControls(): void { Controls.showPage() }
		function toggleWorkspaces(): void {
			if (Compositor.isHyprland || Compositor.isI3)
				Config._.workspacesOverview.visible = !Config._.workspacesOverview.visible
		}
		function lock(): void { SessionLock.lock() }
		function toggleDoNotDisturb(): void { NotificationStore.setDoNotDisturb(!NotificationStore.doNotDisturb) }
	}

	LazyLoader {
		active: Compositor.isHyprland

		Scope {
			GlobalShortcut {
				name: "launcher:toggle"
				description: "open and close search and widgets"
				onPressed: launcherVisible = !launcherVisible
			}

			GlobalShortcut {
				name: "settings:open"
				description: "open the settings window"
				onPressed: SettingsControl.show()
			}

			GlobalShortcut {
				name: "workspaces_overview:toggle"
				description: "open and close the workspaces overview"
				onPressed: Config._.workspacesOverview.visible = !Config._.workspacesOverview.visible
			}

			GlobalShortcut {
				name: "window_switcher:next"
				description: "switch windows, to the next most recently used one"
				onPressed: WindowSwitcher.step(1)
			}

			GlobalShortcut {
				name: "window_switcher:previous"
				description: "switch windows, to the previous one in the list"
				onPressed: WindowSwitcher.step(-1)
			}

			// Bound to the release of Alt, so only its release arrives.
			GlobalShortcut {
				name: "window_switcher:accept"
				description: "finish switching windows"
				onReleased: WindowSwitcher.accept()
			}

			GlobalShortcut {
				name: "window_switcher:cancel"
				description: "stop switching windows"
				onPressed: WindowSwitcher.cancel()
			}

			GlobalShortcut {
				name: "wlogout:toggle"
				description: "open and close the logout menu"
				onPressed: Config._.wLogout.visible = !Config._.wLogout.visible
			}

			GlobalShortcut {
				name: "session:lock"
				description: "lock the screen"
				onPressed: SessionLock.lock()
			}

			GlobalShortcut {
				name: "info_osd:hold"
				description: "show the time/timezones OSD while held"
				onPressed: Config._.infoOsd.visible = true
				onReleased: Config._.infoOsd.visible = false
			}

			GlobalShortcut {
				name: "widgets:toggle"
				description: "open and close search and widgets"
				onPressed: launcherVisible = !launcherVisible
			}

			GlobalShortcut {
				name: "motion:toggle_reduced_motion"
				description: "toggle reduced motion (disables decorative animations like the CPU visualizer spin)"
				onPressed: Config.set("reducedMotion", !Config._.reducedMotion)
			}

			GlobalShortcut {
				name: "notifications:toggle_do_not_disturb"
				description: "hold back or show notification popups"
				onPressed: NotificationStore.setDoNotDisturb(!NotificationStore.doNotDisturb)
			}

			GlobalShortcut {
				name: "media:play_pause"
				description: "toggle the current media track between playing and paused"
				onPressed: {
					if (!Config.mpris.currentPlayer) return
					Config.mpris.currentPlayer.playbackState =
						Config.mpris.currentPlayer.playbackState === MprisPlaybackState.Playing
							? MprisPlaybackState.Paused
							: MprisPlaybackState.Playing
				}
			}

			GlobalShortcut {
				name: "media:play"
				description: "play the current media track"
				onPressed: {
					if (!Config.mpris.currentPlayer) return
					Config.mpris.currentPlayer.playbackState = MprisPlaybackState.Playing
				}
			}

			GlobalShortcut {
				name: "media:pause"
				description: "pause the current media track"
				onPressed: {
					if (!Config.mpris.currentPlayer) return
					Config.mpris.currentPlayer.playbackState = MprisPlaybackState.Paused
				}
			}

			GlobalShortcut {
				name: "media:previous"
				description: "go to the previous media track"
				onPressed: if (Config.mpris.currentPlayer?.canGoPrevious) Config.mpris.currentPlayer.previous()
			}

			GlobalShortcut {
				name: "media:next"
				description: "go to the next media track"
				onPressed: if (Config.mpris.currentPlayer?.canGoNext) Config.mpris.currentPlayer.next()
			}

			GlobalShortcut {
				name: "audio:volume_up"
				description: "increase speaker volume by 5%"
				onPressed: Config.services.audio.changeVolume(0.05)
			}

			GlobalShortcut {
				name: "audio:volume_down"
				description: "decrease speaker volume by 5%"
				onPressed: Config.services.audio.changeVolume(-0.05)
			}

			GlobalShortcut {
				name: "audio:mic_volume_up"
				description: "increase microphone volume by 5%"
				onPressed: Config.services.audio.changeMicVolume(0.05)
			}

			GlobalShortcut {
				name: "audio:mic_volume_down"
				description: "decrease microphone volume by 5%"
				onPressed: Config.services.audio.changeMicVolume(-0.05)
			}

			GlobalShortcut {
				name: "audio:toggle_mute"
				description: "toggle speaker muted state"
				onPressed: Config.services.audio.toggleMute()
			}

			GlobalShortcut {
				name: "audio:mute"
				description: "mute speaker"
				onPressed: Config.services.audio.setMuted(true)
			}

			GlobalShortcut {
				name: "audio:unmute"
				description: "unmute speaker"
				onPressed: Config.services.audio.setMuted(false)
			}

			GlobalShortcut {
				name: "audio:toggle_mic_mute"
				description: "toggle microphone muted state"
				onPressed: Config.services.audio.toggleMicMute()
			}

			GlobalShortcut {
				name: "audio:mic_mute"
				description: "mute microphone"
				onPressed: Config.services.audio.setMicMuted(true)
			}

			GlobalShortcut {
				name: "audio:mic_unmute"
				description: "unmute microphone"
				onPressed: Config.services.audio.setMicMuted(false)
			}
		}
	}
}
