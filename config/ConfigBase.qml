import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "../widget/dashboard"
import qs.io

Singleton {
	id: config
	property JsonAdapter _: root
	readonly property var launcher: Object.assign({
		files: true,
		fileFolder: "",
		fileDepth: 12,
		fileShowHidden: false,
		currencyConversions: true,
		stockLinks: true,
		domainLinks: true,
		domainSuggestions: true,
		weather: true,
		defaultCity: "",
		stockApiKey: "",
	}, root.launcher)

	property real _MIN_MS: 60000
	property real _HOUR_MS: 3600000
	property real _DAY_MS: 86400000
	property int _WIDGET_GRID_COLUMNS: 4
	property int _WIDGET_GRID_SPACING: 16
	readonly property int widgetHeaderHeight: 28
	readonly property int widgetResizeGutterHeight: 16

	function writeConfig() {
		file.writeAdapter()
	}

	function setLauncherSettings(changes: var) {
		root.launcher = Object.assign({}, root.launcher, changes)
		writeConfig()
	}

	function _widgetInstancesArray() {
		const instances = root.widgets.instances
		if (instances === undefined || instances === null)
			return []
		if (Array.isArray(instances))
			return instances.slice()

		const length = Number(instances.length)
		if (Number.isInteger(length) && length >= 0) {
			const next = []
			for (let i = 0; i < length; ++i)
				next.push(instances[i])
			return next
		}

		try {
			const roundTripped = JSON.parse(JSON.stringify(instances))
			return Array.isArray(roundTripped) ? roundTripped : []
		} catch (e) {
			return []
		}
	}

	function widgetInstance(instanceId) {
		return _widgetInstancesArray().find(instance => instance.id === instanceId) ?? null
	}

	function widgetTypeCount(widgetType) {
		return _widgetInstancesArray().filter(instance => instance.type === widgetType).length
	}

	function widgetDefaultGeometry(widgetType) {
		const definition = widgetDefinition(widgetType) ?? {}
		return {
			width: definition.defaultWidth ?? 240,
			height: definition.defaultHeight ?? 180,
		}
	}

	function widgetGeometry(instance, index = -1, instances = null) {
		const list = instances ?? _widgetInstancesArray()
		const resolvedIndex = index >= 0 ? index : Math.max(0, list.findIndex(candidate => candidate.id === instance.id))
		const fallback = widgetDefaultGeometry(instance.type)
		const width = instance.width ?? fallback.width
		const height = instance.height ?? fallback.height + widgetHeaderHeight + widgetResizeGutterHeight
		return {
			x: instance.x ?? _WIDGET_GRID_SPACING + (resolvedIndex % _WIDGET_GRID_COLUMNS) * (fallback.width + _WIDGET_GRID_SPACING),
			y: instance.y ?? _WIDGET_GRID_SPACING + Math.floor(resolvedIndex / _WIDGET_GRID_COLUMNS) * (fallback.height + _WIDGET_GRID_SPACING),
			width,
			height,
		}
	}

	function addWidgetInstance(widgetType, initialState = {}, revealOverlay = true) {
		const next = _widgetInstancesArray()
		const instance = Object.assign({
			id: `${widgetType}:${Date.now()}:${next.length}`,
			type: widgetType,
		}, initialState)
		next.push(instance)
		root.widgets.instances = next
		root.widgets.visible = revealOverlay
		writeConfig()
		return instance.id
	}

	function updateWidgetInstance(instanceId, patch) {
		const next = _widgetInstancesArray()
		const index = next.findIndex(instance => instance.id === instanceId)
		if (index === -1) return
		next[index] = Object.assign({}, next[index], patch)
		root.widgets.instances = next
		writeConfig()
	}

	function _removeWidgetInstances(matches) {
		const instances = _widgetInstancesArray()
		const next = []
		for (let i = 0; i < instances.length; ++i) {
			const instance = instances[i]
			if (matches(instance)) continue
			if (i === next.length || (instance.x != null && instance.y != null)) {
				next.push(instance)
				continue
			}
			const { x, y } = widgetGeometry(instance, i, instances)
			next.push(Object.assign({}, instance, { x, y }))
		}
		if (next.length === instances.length) return
		root.widgets.instances = next
		writeConfig()
	}

	function removeWidgetInstance(instanceId) {
		_removeWidgetInstances(instance => instance.id === instanceId)
	}

	function removeLastWidgetInstanceOfType(widgetType) {
		const instance = _widgetInstancesArray().reverse().find(instance => instance.type === widgetType)
		if (instance) removeWidgetInstance(instance.id)
	}

	function removeAllWidgetInstancesOfType(widgetType) {
		_removeWidgetInstances(instance => instance.type === widgetType)
	}

	function resetWidgetLayout() {
		root.widgets.instances = _widgetInstancesArray().map(instance => {
			const next = Object.assign({}, instance)
			delete next.x
			delete next.y
			delete next.width
			delete next.height
			return next
		})
		writeConfig()
	}

	function widgetDefinition(widgetType) {
		return config.widgetRegistry[widgetType] ?? null
	}

	readonly property var widgetRegistry: ({
		WidgetPaletteWidget: {
			label: "Widget Manager",
			component: widgetPaletteWidgetComponent,
			internal: true,
			defaultWidth: 380,
			defaultHeight: 320,
		},
		ClockDashboardWidget: {
			label: "Clock",
			keywords: "time world timezone",
			component: clockDashboardWidgetComponent,
			defaultWidth: 220,
			defaultHeight: 120,
		},
		CalendarWidget: {
			label: "Calendar",
			component: calendarWidgetComponent,
			defaultWidth: 260,
			defaultHeight: 260,
		},
		EventsWidget: {
			label: "Events",
			component: eventsWidgetComponent,
			defaultWidth: 280,
			defaultHeight: 280,
		},
		NotesWidget: {
			label: "Notes",
			component: notesWidgetComponent,
			defaultWidth: 260,
			defaultHeight: 260,
		},
		LauncherWidget: {
			label: "Launcher",
			component: launcherWidgetComponent,
			defaultWidth: 280,
			defaultHeight: 320,
		},
		CalculatorWidget: {
			label: "Calculator",
			component: calculatorWidgetComponent,
			defaultWidth: 260,
			defaultHeight: 360,
		},
		StopwatchWidget: {
			label: "Stopwatch",
			component: stopwatchWidgetComponent,
			defaultWidth: 240,
			defaultHeight: 220,
		},
		TimerWidget: {
			label: "Timer",
			component: timerWidgetComponent,
			defaultWidth: 240,
			defaultHeight: 180,
		},
		WorkspaceSwitcherWidget: {
			label: "Workspace switcher",
			keywords: "workspace desktop switch",
			component: workspaceSwitcherComponent,
			defaultWidth: 280,
			defaultHeight: 160,
		},
		TrayWidget: {
			label: "System tray",
			keywords: "tray status icons notification indicator",
			component: trayWidgetComponent,
			defaultWidth: 224,
			defaultHeight: 52,
		},
		ActiveWindowWidget: {
			label: "Active window title",
			keywords: "focused window title app",
			component: activeWindowComponent,
			defaultWidth: 260,
			defaultHeight: 48,
		},
		WindowPreviewWidget: {
			label: "Window preview",
			keywords: "window preview live screencopy capture",
			component: windowPreviewComponent,
			defaultWidth: 300,
			defaultHeight: 210,
		},
		WorkspacePreviewWidget: {
			label: "Workspace preview",
			keywords: "workspace overview preview live screencopy capture",
			component: workspacePreviewComponent,
			defaultWidth: 320,
			defaultHeight: 220,
		},
		MediaWidget: {
			label: "Media controls",
			keywords: "music player playback",
			component: mediaWidgetComponent,
			defaultWidth: 256,
			defaultHeight: 126,
		},
		AudioWidget: {
			label: "Volume controls",
			keywords: "audio sound microphone speaker mute",
			component: audioWidgetComponent,
			defaultWidth: 248,
			defaultHeight: 144,
		},
		SystemMonitorWidget: {
			label: "System monitor",
			keywords: "cpu ram memory usage performance",
			component: systemMonitorWidgetComponent,
			defaultWidth: 224,
			defaultHeight: 138,
		},
	})

	Component { id: clockDashboardWidgetComponent; ClockDashboardWidget {} }
	Component { id: widgetPaletteWidgetComponent; WidgetPaletteWidget {} }
	Component { id: calendarWidgetComponent; CalendarWidget {} }
	Component { id: eventsWidgetComponent; EventsWidget {} }
	Component { id: notesWidgetComponent; NotesWidget {} }
	Component { id: launcherWidgetComponent; LauncherWidget {} }
	Component { id: calculatorWidgetComponent; CalculatorWidget {} }
	Component { id: stopwatchWidgetComponent; StopwatchWidget {} }
	Component { id: timerWidgetComponent; TimerWidget {} }

	Component { id: workspaceSwitcherComponent; WorkspaceSwitcherWidget {} }
	Component { id: trayWidgetComponent; TrayWidget {} }
	Component { id: activeWindowComponent; ActiveWindowWidget {} }
	Component { id: windowPreviewComponent; WindowPreviewWidget {} }
	Component { id: workspacePreviewComponent; WorkspacePreviewWidget {} }
	Component { id: mediaWidgetComponent; MediaWidget {} }
	Component { id: audioWidgetComponent; AudioWidget {} }
	Component { id: systemMonitorWidgetComponent; SystemMonitorWidget {} }

	property QtObject screens: QtObject {
		property ShellScreen primary: getScreen(root.screens.primary) ?? Quickshell.screens[0]
	}

	property QtObject mpris: QtObject {
		readonly property list<MprisPlayer> players: Mpris.players.values
		property MprisPlayer selectedPlayer: null
		readonly property MprisPlayer currentPlayer: players.includes(selectedPlayer) ? selectedPlayer
			: players.find(player => player.isPlaying) ?? players[0] ?? null
	}

	property QtObject wallpapers: QtObject {
		property Component effect: MultiEffect { colorization: 0.3; colorizationColor: Qt.rgba(0.05, 0.05, 0.05, 1.0) }
	}

	property font font: Qt.font({ family: root.font.family })

	PwObjectTracker {
		objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
	}

	function isSpecialWorkspace(name: string): bool {
		return /^special:/i.test(name);
	}

	function formatDateTime(date: date, format = Locale.LongFormat): string {
		return date.toLocaleString(root.dateLocale, format)
	}

	function formatDate(date: date, format = Locale.LongFormat): string {
		return date.toLocaleDateString(root.dateLocale, format)
	}

	function formatTime(date: date, format = Locale.LongFormat): string {
		return date.toLocaleTimeString(root.dateLocale, format)
	}

	function withBgOpacity(color: string): string {
		return color.replace("#", "#" + (0 | _.backgroundOpacity * 255).toString(16).padStart(2, "0"))
	}

	function url(path: string, prefix = ""): url { return Qt.resolvedUrl("../" + prefix + path) }
	function iconUrl(path: string): url { return url(path, "icon/") }
	function imageUrl(path: string): url { return url(path, "image/") }
	function soundUrl(path: string): url { return url(path, "sound/") }
	function videoUrl(path: string): url { return url(path, "video/") }

	function getScreen(name: string): ShellScreen {
		return Quickshell.screens.find(screen => screen.name === name) ??
			Quickshell.screens.find(screen => screen.name.startsWith(name)) ??
			Quickshell.screens.find(screen => screen.name.includes(name)) ??
			Quickshell.screens[0]
	}

	property QtObject services: QtObject {
		property var audio: QtObject {
			property bool initialized: volume === volume && micVolume === micVolume // check for NaNs
			// cannot be `string` as they are initially `undefined`
			property var name: Pipewire.defaultAudioSink?.nickname
			property var micName: Pipewire.defaultAudioSource?.nickname
			property real volume: Pipewire.defaultAudioSink?.audio?.volume ?? 0
			property real micVolume: Pipewire.defaultAudioSource?.audio?.volume ?? 0
			property bool muted: Pipewire.defaultAudioSink?.audio?.muted ?? false
			property bool micMuted: Pipewire.defaultAudioSource?.audio?.muted ?? false

			function setVolume(volume: real) {
				if (!Pipewire.defaultAudioSink?.audio) return
				Pipewire.defaultAudioSink.audio.volume = volume
			}

			function changeVolume(change: real) {
				if (!Pipewire.defaultAudioSink?.audio) return
				Pipewire.defaultAudioSink.audio.volume += change
			}

			function setMicVolume(volume: real) {
				if (!Pipewire.defaultAudioSource?.audio) return
				Pipewire.defaultAudioSource.audio.volume = volume
			}

			function changeMicVolume(change: real) {
				if (!Pipewire.defaultAudioSource?.audio) return
				Pipewire.defaultAudioSource.audio.volume += change
			}

			function setMuted(muted: bool) {
				if (!Pipewire.defaultAudioSink?.audio) return
				Pipewire.defaultAudioSink.audio.muted = muted
			}

			function toggleMute() { setMuted(!muted) }

			function setMicMuted(muted: bool) {
				if (!Pipewire.defaultAudioSource?.audio) return
				Pipewire.defaultAudioSource.audio.muted = muted
			}

			function toggleMicMute() { setMicMuted(!micMuted) }
		}
		property var network: NetworkManager
		property var compositor: Compositor
	}

	FileView {
		id: file
		path: url("config.json")
		// Quickshell 0.3.2 can crash if hot reload moves a reused Wayland panel
		// to the fallback monitor. Load config.json before windows are reused.
		Component.onCompleted: waitForJob()
		// Keep a file-change reload from racing a subsequent config edit.
		blockWrites: true
		watchChanges: true
		onFileChanged: reload()

		JsonAdapter {
			id: root
			property string name: "you"
			property bool owo: false
			property bool widgetsAcrossAllScreens: false
			// Lower default alpha for a glassmorphism feel: panels read as translucent
			// tinted glass rather than solid cards. Compositor-side blur (hyprland.conf
			// layerrule on the shell:* namespaces) is what keeps content legible behind them.
			property real backgroundOpacity: 0.55
			property bool moreTransparency: false
			property bool reducedMotion: false
			property bool liveWindowPreviews: false
			property bool liveWorkspacePreviews: true
			property int workspaceCount: 9
			property url baseUrl: ""
			property int frameRate: 60
			property var locale: undefined
			property var dateLocale: root.locale
			property string terminal: Quickshell.env("TERMINAL") || "ghostty"
			property string shell: Quickshell.env("SHELL") ?? "bash"

			property JsonObject screens: JsonObject {
				property string primary: "HDMI-A-1"
			}

			property bool debug: false
			property JsonObject debugFlags: JsonObject {
				property bool debugRectangles: root.debug && true
			}

			property JsonObject activateLinux: JsonObject {
				property string name: (root.owo ? "Linuwux" : "Linux")
			}

			property JsonObject network: JsonObject {
				property string interface_: "wlp10s0" // enp11s0, wlan0, eth0
			}

			property JsonObject wallpapers: JsonObject {
				property string folder: Quickshell.env("HOME") + "/.config/wallpapers/"
				property list<string> formats: ["*"]
				property real seed: Math.floor((Number(Time.time) - 7.5 * _HOUR_MS - Time.time.getTimezoneOffset() * _MIN_MS) / _DAY_MS)
				property JsonObject panorama: JsonObject {
					property real fov: 60
					property real minFov: 10
					property real maxFov: 135
					property real rightClickZoom: 2
					property real fovAnimationDuration: 100
					property real scrollExponent: 1.05
				}
			}

			property JsonObject font: JsonObject {
				property string family: "Noto Sans"
			}

			property JsonObject shaderWallpaper: JsonObject {
				property string shader: "Night_Sky"
				// property string shader: "../shader/full_spectrum_cyber.frag.qsb"
				property real speed: 1.0
				property bool mouse: true
				property real mouseSpeedBias: 1.0
				property string channel0: imageUrl("blank.png")
				property string channel1: imageUrl("blank.png")
				property string channel2: imageUrl("blank.png")
				property string channel3: imageUrl("blank.png")
			}

			property JsonObject workspacesOverview: JsonObject {
				property bool visible: false
				property bool showSpecial: false
				property bool livePreviews: true
			}

			property JsonObject wLogout: JsonObject {
				property bool visible: false
			}

			property JsonObject infoOsd: JsonObject {
				property bool visible: false
			}

			property var launcher: ({})

			property JsonObject widgets: JsonObject {
				property string mode: "overlay" // "overlay" or "background"
				property bool visible: false
				property var instances: []
			}

			property JsonObject crankableImage: JsonObject {
				property bool enabled: false
				property bool showCrank: true
				property real opacity: 0.25
				property var minimumAngle: null
				property var maximumAngle: null
			}

			property JsonObject crankableVideo: JsonObject {
				property bool enabled: false
				property string source: ""
				property bool muted: true
				property real chargeSecondsPerTurn: 3
				property real capacitySeconds: 9
				property string effectsSource: ""
			}

			property JsonObject bouncingMaskedShader: JsonObject {
				property real opacity: 0.3
				property real speed: 1.0
				property bool mouse: false
				property real mouseSpeedBias: 1.0
				property real velocityX: 256.0
				property real velocityY: 192.0
				// the cycle length of full_spectrum_cyber is 20
				property real timeMod: 1000.0 // 0.0
				property string shader: "full_spectrum_cyber_masked"
				property string mask: imageUrl("crewmate_transparenter_cropped_negative.png")
				property int maskWidth: -1
				property int maskHeight: 208
				property string channel0: imageUrl("blank.png")
				property string channel1: imageUrl("blank.png")
				property string channel2: imageUrl("blank.png")
				property string channel3: imageUrl("blank.png")
			}

			property JsonObject style: JsonObject {
				property color primaryFg: "#a0e0ffff"
				// Pale-cyan family (matches barItem's e0ffff hue) with fixed low
				// alphas rather than withBgOpacity (which would give ~55% and read as
				// a heavy cyan wash). Alpha hierarchy:
				//   barItem idle #10 (6%) < primaryBg #14 (8%) < bar.bg #18 (9%)
				//   < barItem hover #20 (12%) < secondaryBg #24 (14%)
				//   < primaryHoverBg #30 (19%) < widget.hoverBg #38 (22%)
				property color primaryBg: "#14e0ffff"
				property color primaryHoverBg: "#30e0ffff"
				property color secondaryFg: "#40e0ffff"
				property color secondaryBg: "#24e0ffff"
				property color selectionBg: withBgOpacity("#e0ffff")
				property color accentFg: "#a0ffaaaa"
				property color highlightBg: "#30ffeef8"

				// Glassmorphism tokens: frosted-glass surfaces are translucent tint
				// (the bg colors above carry alpha inline) plus a subtle hairline
				// border and a soft drop shadow. No backdrop blur — deliberately not
				// used here (Wayland/compositor blur is out of scope and was explicitly
				// declined).
				property JsonObject glass: JsonObject {
					property color border: "#26ffffff" // ~15% white hairline
					property color borderHover: "#40ffffff"
					property int borderWidth: 1
					property int radius: 12

					// MultiEffect (QtQuick.Effects) drop-shadow params for glass panels
					// that have room to render one (popups, cards, OSDs). Full-bleed bars
					// flush against a screen edge have no surface headroom for a shadow
					// and skip it.
					property color shadowColor: "#70000000"
					property real shadowBlur: 0.6
					property int shadowVerticalOffset: 3
					property int shadowHorizontalOffset: 0
				}

				// fallback values for arbitrary rectangles
				property JsonObject rectangle: JsonObject {
					property int radius: 4

					property color bg: root.style.highlightBg
					property color fg: "#00ffeef8"
				}

				property JsonObject textSelection: JsonObject {
					property color bg: root.style.selectionBg
				}

				property JsonObject popup: JsonObject {
					property int gap: 8
				}

				property JsonObject icon: JsonObject {
					property int size: 32
				}

				property JsonObject widget: JsonObject {
					property int radius: 8
					property int margins: 4
					property int border: root.style.glass.borderWidth
					property int fontSize: 11

					property color fg: root.style.primaryFg
					property color bg: root.style.secondaryBg
					property color accent: root.style.accentFg
					property color hoverBg: "#38e0ffff"
					property color outline: root.style.glass.border
				}

				property JsonObject button: JsonObject {
					property int radius: 8
					property int margins: 4
					property int border: 0
					property int fontSize: 11

					property color fg: root.style.widget.fg
					property color bg: root.style.primaryBg
					property color accent: root.style.accentFg
					property color hoverBg: root.style.widget.hoverBg
					property color outline: root.style.widget.outline

					property int animationDuration: 150
					
					property real pressedScale: 0.9
					property real pressedScaleSpeed: 2
				}

				property JsonObject tooltip: JsonObject {
					property color fg: root.style.button.fg
					property color bg: root.style.button.bg
					property color outline: root.style.button.outline

					property int delay: 1000
					property int timeout: 5000
				}

				property JsonObject window: JsonObject {
					property int radius: root.style.glass.radius
					property int margins: 4
					property int border: root.style.glass.borderWidth
					property int fontSize: 11

					property color fg: root.style.widget.fg
					property color bg: root.style.widget.bg
					property color accent: root.style.widget.accent
					property color hoverBg: root.style.widget.hoverBg
					property color outline: root.style.widget.outline
				}

				property JsonObject iconButton: JsonObject {
					property int size: 32
				}

				property JsonObject panel: JsonObject {
					property int radius: root.style.widget.radius * 2
					property int margins: root.style.widget.margins * 2
					property int innerRadius: root.style.panel.radius - root.style.panel.margins

					property color fg: root.style.window.fg
					property color bg: root.style.window.bg
					property color accent: root.style.window.accent
					property color hoverBg: root.style.window.hoverBg
					property color outline: root.style.window.outline
				}

				property JsonObject bar: JsonObject {
					// Same e0ffff pale-cyan hue as barItem, same alpha the old
					// grayish-blue c8c8d0 tone used -- keeps the bar shell consistent
					// with the buttons that sit on top of it.
					property color bg: "transparent"
					property color outline: "#00ffffff"
					property color shadow: "transparent"
				}

				property JsonObject hBar: JsonObject {
					property int radius: root.style.glass.radius
					property int margins: root.style.widget.margins
					property int border: root.style.widget.border
					// NOTE: Currently unused
					property int fontSize: 11
					property int height: 32
				}

				property JsonObject barItem: JsonObject {
					property int radius: 4
					property int margins: root.style.button.margins

					// Non-hover bg shares hoverBg's hue (e0ffff), just at lower alpha, so
					// hovering reads as a brightness/opacity shift rather than a hue jump.
					property color bg: root.moreTransparency ? "#00000000" : "#10e0ffff"
					property color hoverBg: "#20e0ffff"
					property color outline: "#00ffffff"
				}

				property JsonObject selection: JsonObject {
					property int radius: root.style.widget.radius
					property int border: root.style.widget.border

					property color bg: "#66001017"
					property color outline: "#ee33ccff"
					property color outlineInvalid: "#aa595959"
				}

				property JsonObject mediaPlayer: JsonObject {
					property int imageSize: 256
					property int controlsGap: 16
					property int controlGap: 8
				}

				property JsonObject visualizer: JsonObject {
					property int gap: 4

					property color barsBg: root.style.rectangle.bg
					property color barsFg: root.style.rectangle.fg
				}

				property JsonObject cpu: JsonObject {
					property color iowaitFg: "#a0ff8844"
				}

				property JsonObject greeter: JsonObject {
					property color fg: root.style.secondaryFg
					property color bg: root.style.panel.bg
					property color outline: root.style.panel.outline
				}

				property JsonObject activateLinux: JsonObject {
					property color fg: root.style.secondaryFg
					property color bg: root.style.panel.bg
					property color outline: root.style.panel.outline
				}

				property JsonObject workspacesOverview: JsonObject {
					property color fg: root.style.panel.fg
					property color bg: "transparent" // root.style.panel.bg
					property color accent: root.style.panel.accent
					property color hoverBg: root.style.panel.hoverBg
					property color outline: root.style.panel.outline
					property color specialOutline: "#c0ffaa33"
					property int specialBorder: 2
				}

				property JsonObject wLogout: JsonObject {
					property color bg: "#e60c0c0c"
					property color buttonBg: "#1e1e1e"
					property color buttonHoverBg: "#3700b3"
				}

				property JsonObject trayStatus: JsonObject {
					property int iconSize: 16
				}

				property JsonObject network: JsonObject {
					property color uploadFg: "#a088ffaa"
					property color downloadFg: "#a0ff88aa"
				}
			}

			property real iconOpacity: 0xa0 / 0xff
		}
	}
}
