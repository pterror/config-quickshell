import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../library/Holidays.mjs" as Holidays
import "../library/Speech.mjs" as Speech
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.io

Singleton {
	id: config
	readonly property var launcher: root.launcher

	property real _MIN_MS: 60000
	property real _HOUR_MS: 3600000
	property real _DAY_MS: 86400000
	property int _WIDGET_GRID_COLUMNS: 4
	property int _WIDGET_GRID_SPACING: 16
	readonly property int widgetHeaderHeight: 28
	readonly property int widgetResizeGutterHeight: 16

	// Apply speech at display time so stored values, lookups and input stay literal.
	readonly property string speechStyle: root.greeter.speech
	function speak(message: string, override = ""): string {
		return Speech.format(message, speechStyle, override, root.greeter.speechFormat,
			root.greeter.letterCase, root.greeter.alphabet, root.greeter.glyphs, config.holidayYear)
	}

	// Why config.json can't be used, or "". Changes apply but aren't saved until it's fixed.
	readonly property alias fileError: store.fileError

	// A path names a setting under `_`, such as "style.glass.radius" or "launcher.weather".
	function get(path: string): var { return store.get(path) }
	// Applies and saves a setting. Returns false if it's invalid or couldn't be saved.
	function set(path: string, value: var): bool { return store.set({ [path]: value }) }
	// Returns a setting, or every setting in a group such as "style.glass", to its default.
	function reset(path: string): bool { return store.reset([path]) }
	// The same for several settings at once, as { path: value } and as a list of paths.
	function setAll(values: var): bool { return store.set(values) }
	function resetAll(paths: var): bool { return store.reset(paths) }
	// Applies a value that is still changing without saving it. Follow it with set() or reset().
	function preview(path: string, value: var): bool { return store.preview({ [path]: value }) }
	// Whether the user chose this setting, even if it equals its default, or any setting in a group.
	function isChosen(path: string): bool { return store.isChosen(path) }

	// Search providers declare their own switches, so their defaults arrive when they load.
	function addLauncherDefaults(values: var) { store.addDefaults("launcher", values) }

	readonly property alias widgetHistory: history

	// Every change the shell makes to widget instances goes through here.
	function _setWidgetInstances(instances: var) {
		const before = _widgetInstancesArray()
		set("widgets.instances", instances)
		history.recordInstances(before, _widgetInstancesArray())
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
		_setWidgetInstances(next)
		root.widgets.visible = revealOverlay
		return instance.id
	}

	function updateWidgetInstance(instanceId, patch) {
		updateWidgetInstances({ [instanceId]: patch })
	}

	// Takes { instanceId: patch } and saves all of it as one change.
	function updateWidgetInstances(patches) {
		const instances = _widgetInstancesArray()
		if (!instances.some(instance => patches[instance.id])) return
		_setWidgetInstances(instances.map(instance => patches[instance.id]
			? Object.assign({}, instance, patches[instance.id]) : instance))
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
		_setWidgetInstances(next)
	}

	function removeWidgetInstance(instanceId) {
		removeWidgetInstances([instanceId])
	}

	function removeWidgetInstances(instanceIds) {
		_removeWidgetInstances(instance => instanceIds.includes(instance.id))
	}

	// Adds complete instances except for their IDs, which it returns.
	function addWidgetInstances(instances) {
		const next = _widgetInstancesArray()
		const added = instances.map((instance, index) => Object.assign({}, instance,
			{ id: `${instance.type}:${Date.now()}:${next.length + index}` }))
		_setWidgetInstances(next.concat(added))
		return added.map(instance => instance.id)
	}

	function removeLastWidgetInstanceOfType(widgetType) {
		const instance = _widgetInstancesArray().reverse().find(instance => instance.type === widgetType)
		if (instance) removeWidgetInstance(instance.id)
	}

	function removeAllWidgetInstancesOfType(widgetType) {
		_removeWidgetInstances(instance => instance.type === widgetType)
	}

	function resetWidgetLayout() {
		_setWidgetInstances(_widgetInstancesArray().map(instance => {
			const next = Object.assign({}, instance)
			delete next.x
			delete next.y
			delete next.width
			delete next.height
			return next
		}))
	}

	function widgetDefinition(widgetType) {
		return config.widgetRegistry[widgetType] ?? null
	}

	readonly property var widgetRegistry: ({
		WidgetPaletteWidget: {
			label: "Widget Manager",
			internal: true,
			defaultWidth: 380,
			defaultHeight: 320,
		},
		ClockDashboardWidget: {
			label: "Clock",
			keywords: "time world timezone",
			defaultWidth: 220,
			defaultHeight: 120,
		},
		CalendarWidget: {
			label: "Calendar",
			defaultWidth: 260,
			defaultHeight: 260,
		},
		EventsWidget: {
			label: "Events",
			defaultWidth: 280,
			defaultHeight: 280,
		},
		NotificationsWidget: {
			label: "Notifications",
			keywords: "notification history center do not disturb",
			defaultWidth: 320,
			defaultHeight: 360,
		},
		NotesWidget: {
			label: "Notes",
			defaultWidth: 260,
			defaultHeight: 260,
		},
		LauncherWidget: {
			label: "Launcher",
			defaultWidth: 280,
			defaultHeight: 320,
		},
		CalculatorWidget: {
			label: "Calculator",
			defaultWidth: 260,
			defaultHeight: 360,
		},
		StopwatchWidget: {
			label: "Stopwatch",
			defaultWidth: 240,
			defaultHeight: 220,
		},
		TimerWidget: {
			label: "Timer",
			defaultWidth: 240,
			defaultHeight: 180,
		},
		TrayWidget: {
			label: "System tray",
			keywords: "tray status icons notification indicator",
			defaultWidth: 224,
			defaultHeight: 52,
		},
		ActiveWindowWidget: {
			label: "Active window title",
			keywords: "focused window title app",
			defaultWidth: 260,
			defaultHeight: 48,
		},
		WindowPreviewWidget: {
			label: "Window preview",
			keywords: "window preview live screencopy capture",
			defaultWidth: 300,
			defaultHeight: 210,
		},
		WorkspacePreviewWidget: {
			label: "Workspaces",
			keywords: "workspace desktop switch switcher overview preview live screencopy capture",
			defaultWidth: 320,
			defaultHeight: 220,
		},
		// The same widget, as it was saved before the two became one.
		WorkspaceSwitcherWidget: {
			label: "Workspaces",
			retired: true,
			defaultWidth: 280,
			defaultHeight: 160,
		},
		MediaWidget: {
			label: "Media controls",
			keywords: "music player playback",
			defaultWidth: 256,
			defaultHeight: 126,
		},
		AudioWidget: {
			label: "Volume controls",
			keywords: "audio sound microphone speaker mute",
			defaultWidth: 248,
			defaultHeight: 144,
		},
		SystemMonitorWidget: {
			label: "System monitor",
			keywords: "cpu ram memory usage performance",
			defaultWidth: 224,
			defaultHeight: 138,
		},
		ControlWidget: {
			label: "Control",
			keywords: "crank game slider button toy wallpaper volume close window",
			defaultWidth: 160,
			defaultHeight: 160,
		},
	})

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

	readonly property var dateLocale: root.dateLocale ? Qt.locale(root.dateLocale) : Qt.locale()

	function formatDateTime(date: date, format = Locale.LongFormat): string {
		return date.toLocaleString(dateLocale, format)
	}

	function formatDate(date: date, format = Locale.LongFormat): string {
		return date.toLocaleDateString(dateLocale, format)
	}

	function formatTime(date: date, format = Locale.LongFormat): string {
		return date.toLocaleTimeString(dateLocale, format)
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
		id: holidayFile
		path: config.url("data/holidays.json")
		blockLoading: true
	}
	readonly property var holidayData: JSON.parse(holidayFile.text() || '{"regions": {}, "events": [], "zones": {}}')
	readonly property int holidayYear: Time.time.getFullYear()
	// A zone can also identify the state when the locale only gives us a country.
	property string _zone: (Quickshell.env("TZ") || "").replace(/^:/, "")
	readonly property string automaticHolidayRegion: Holidays.region(dateLocale.name, _zone, holidayData)
	readonly property string holidayRegion: root.greeter.region || automaticHolidayRegion
	readonly property var _holidayDefaults: Holidays.defaults(holidayRegion, holidayData, holidayYear)
	on_HolidayDefaultsChanged: Qt.callLater(_updateHolidays)

	function _updateHolidays() {
		store.addDefaults("greeter", { holidays: _holidayDefaults })
	}

	Process {
		command: ["readlink", "-f", "/etc/localtime"]
		Component.onCompleted: running = !config._zone
		stdout: StdioCollector {
			onStreamFinished: config._zone = text.trim().split("/zoneinfo/").pop()
		}
	}

	SettingsStore {
		id: store
		settings: root
		path: url("config.json")
		excluded: [
			"baseUrl", "wallpapers.seed", "workspacesOverview.visible",
			"wLogout.visible", "infoOsd.visible", "widgets.visible",
		]
	}

	WidgetHistory {
		id: history
		instances: () => {
			store.refresh()
			return config._widgetInstancesArray()
		}
		apply: instances => config._setWidgetInstances(instances)
	}

	// Survives a hot reload but not a restart. infoOsd.visible is left out because the reload can
	// swallow the key release that hides it.
	PersistentProperties {
		reloadableId: "openState"
		property alias workspacesOverviewVisible: workspacesOverview.visible
		property alias wLogoutVisible: wLogout.visible
		property alias widgetsVisible: widgets.visible
	}

	// The settings with their defaults. A default bound to another setting follows it until the user
	// chooses a value.
	readonly property QtObject _: QtObject {
		id: root
		property string name: "you"
		property var greeter: ({
			speech: "plain", speechFormat: "✦ {text} ✦", letterCase: "original",
			alphabet: "normal", glyphs: "", region: "", holidays: [],
		})
		property bool widgetsAcrossAllScreens: false
		// Lower default alpha for a glassmorphism feel: panels read as translucent
		// tinted glass rather than solid cards. Compositor-side blur (hyprland.conf
		// layerrule on the shell:* namespaces) is what keeps content legible behind them.
		property real backgroundOpacity: 0.55
		property bool moreTransparency: false
		property bool reducedMotion: false
		// Whether preview widgets are live if their own settings don't say.
		property bool liveWindowPreviews: false
		property bool liveWorkspacePreviews: true
		property int workspaceCount: 9
		property url baseUrl: ""
		property int frameRate: 60
		// The locale that dates and times are written in, such as "en_GB", or "" for the system's.
		property string dateLocale: ""
		property string terminal: Quickshell.env("TERMINAL") || "ghostty"
		property string shell: Quickshell.env("SHELL") ?? "bash"

		property QtObject screens: QtObject {
			property string primary: "HDMI-A-1"
		}

		property bool debug: false
		property QtObject debugFlags: QtObject {
			property bool debugRectangles: root.debug && true
		}

		property QtObject activateLinux: QtObject {
			property string name: "Linux"
		}

		property QtObject network: QtObject {
			property string interface_: "wlp10s0" // enp11s0, wlan0, eth0
		}

		property QtObject wallpapers: QtObject {
			property string folder: Quickshell.env("HOME") + "/.config/wallpapers/"
			property list<string> formats: ["*"]
			// { <screen name>: { rotation, zoom, x, y } }, which WallpaperView describes and changes.
			property var views: ({})
			// How bright the plain background behind the 3D model is at night, where 1 is as by day.
			property real nightBrightness: 0.35
			property real seed: Math.floor((Number(Time.time) - 7.5 * _HOUR_MS - Time.time.getTimezoneOffset() * _MIN_MS) / _DAY_MS)
			property QtObject panorama: QtObject {
				property real fov: 60
				property real minFov: 10
				property real maxFov: 135
				property real rightClickZoom: 2
				property real fovAnimationDuration: 100
				property real scrollExponent: 1.05
			}
		}

		property QtObject font: QtObject {
			property string family: "Noto Sans"
		}

		property QtObject shaderWallpaper: QtObject {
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

		property QtObject workspacesOverview: QtObject {
			id: workspacesOverview
			property bool visible: false
			property bool showSpecial: false
			property bool livePreviews: true
		}

		property QtObject wLogout: QtObject {
			id: wLogout
			property bool visible: false
		}

		property QtObject infoOsd: QtObject {
			property bool visible: false
		}

		property QtObject bar: QtObject {
			property bool settingsButton: true
		}

		property var launcher: ({
			barButton: true,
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
			webSearchEngine: "ddg",
			slackpkgIndex: "/var/lib/slackpkg/CHECKSUMS.md5",
		})

		property QtObject widgets: QtObject {
			id: widgets
			property string mode: "overlay" // "overlay" or "background"
			property bool visible: false
			property var instances: []
		}

		// The shell's regular windows, such as the settings.
		property QtObject windows: QtObject {
			// Of the background only.
			property real opacity: 1
		}

		property QtObject lock: QtObject {
			// A QML file to use in place of the password field, relative to the shell's folder. It works
			// like a text field (`text`, `accepted()`) or like a button (`clicked()` when a game is won,
			// `canceled()` when it is lost). See window/LockScreen.qml.
			property string input: ""
			// What winning does: "password" brings up the password field, "unlock" unlocks without one.
			property string win: "password"
			property bool beforeSleep: true
			// A file in /etc/pam.d. If it doesn't exist, the system's "login" is used.
			property string pamService: "login"
		}

		property QtObject notifications: QtObject {
			// Holds back popups, except critical ones. They still go to the history.
			property bool doNotDisturb: false
			// How long a popup stays, in ms, if its app leaves that to the desktop.
			property int popupDuration: 6000
			property int historyLimit: 200
		}

		property QtObject crankableImage: QtObject {
			property bool enabled: false
			property bool showCrank: true
			// A name from control/value/, or "" for the plain one.
			property string control: "HandCrank"
			property real opacity: 0.25
			property var minimumAngle: null
			property var maximumAngle: null
		}

		// Which controls to use, as names from control/. README.md there describes them.
		property QtObject controls: QtObject {
			// In the volume controls. "" is the plain bar.
			property string volume: ""
			property string microphone: ""
			// Controls on the desktop, each with { control, drives, x, y }, where `drives` is a name from
			// target/. Optional: width, height, opacity, properties for the control, and the name of
			// the only screen to have it.
			property var desktop: []
		}

		property QtObject crankableVideo: QtObject {
			property bool enabled: false
			property string source: ""
			property bool muted: true
			property real chargeSecondsPerTurn: 3
			property real capacitySeconds: 9
			property string effectsSource: ""
		}

		property QtObject bouncingMaskedShader: QtObject {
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

		property QtObject style: QtObject {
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
			property QtObject glass: QtObject {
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
			property QtObject rectangle: QtObject {
				property int radius: 4

				property color bg: root.style.highlightBg
				property color fg: "#00ffeef8"
			}

			property QtObject textSelection: QtObject {
				property color bg: root.style.selectionBg
			}

			property QtObject popup: QtObject {
				property int gap: 8
			}

			property QtObject icon: QtObject {
				property int size: 32
			}

			property QtObject widget: QtObject {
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

			property QtObject button: QtObject {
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

			property QtObject tooltip: QtObject {
				property color fg: root.style.button.fg
				property color bg: root.style.button.bg
				property color outline: root.style.button.outline

				property int delay: 1000
				property int timeout: 5000
			}

			property QtObject window: QtObject {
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

			property QtObject iconButton: QtObject {
				property int size: 32
			}

			property QtObject panel: QtObject {
				property int radius: root.style.widget.radius * 2
				property int margins: root.style.widget.margins * 2
				property int innerRadius: root.style.panel.radius - root.style.panel.margins

				property color fg: root.style.window.fg
				property color bg: root.style.window.bg
				property color accent: root.style.window.accent
				property color hoverBg: root.style.window.hoverBg
				property color outline: root.style.window.outline
			}

			property QtObject bar: QtObject {
				// Same e0ffff pale-cyan hue as barItem, same alpha the old
				// grayish-blue c8c8d0 tone used -- keeps the bar shell consistent
				// with the buttons that sit on top of it.
				property color bg: "transparent"
				property color outline: "#00ffffff"
				property color shadow: "transparent"
			}

			property QtObject hBar: QtObject {
				property int radius: root.style.glass.radius
				property int margins: root.style.widget.margins
				property int border: root.style.widget.border
				// NOTE: Currently unused
				property int fontSize: 11
				property int height: 32
			}

			property QtObject barItem: QtObject {
				property int radius: 4
				property int margins: root.style.button.margins

				// Non-hover bg shares hoverBg's hue (e0ffff), just at lower alpha, so
				// hovering reads as a brightness/opacity shift rather than a hue jump.
				property color bg: root.moreTransparency ? "#00000000" : "#10e0ffff"
				property color hoverBg: "#20e0ffff"
				property color outline: "#00ffffff"
			}

			property QtObject selection: QtObject {
				property int radius: root.style.widget.radius
				property int border: root.style.widget.border

				property color bg: "#66001017"
				property color outline: "#ee33ccff"
				property color outlineInvalid: "#aa595959"
			}

			property QtObject mediaPlayer: QtObject {
				property int imageSize: 256
				property int controlsGap: 16
				property int controlGap: 8
			}

			property QtObject visualizer: QtObject {
				property int gap: 4

				property color barsBg: root.style.rectangle.bg
				property color barsFg: root.style.rectangle.fg
			}

			property QtObject cpu: QtObject {
				property color iowaitFg: "#a0ff8844"
			}

			property QtObject greeter: QtObject {
				property color fg: root.style.secondaryFg
				property color bg: root.style.panel.bg
				property color outline: root.style.panel.outline
			}

			property QtObject activateLinux: QtObject {
				property color fg: root.style.secondaryFg
				property color bg: root.style.panel.bg
				property color outline: root.style.panel.outline
			}

			property QtObject workspacesOverview: QtObject {
				property color fg: root.style.panel.fg
				property color bg: "transparent" // root.style.panel.bg
				property color accent: root.style.panel.accent
				property color hoverBg: root.style.panel.hoverBg
				property color outline: root.style.panel.outline
				property color specialOutline: "#c0ffaa33"
				property int specialBorder: 2
			}

			property QtObject wLogout: QtObject {
				property color bg: "#e60c0c0c"
				property color buttonBg: "#1e1e1e"
				property color buttonHoverBg: "#3700b3"
			}

			property QtObject notification: QtObject {
				property int width: 380
				// Nearly opaque, because popups cover arbitrary windows.
				property color bg: "#e6101819"
				// Of the picture sent with one, such as the sender's avatar.
				property int imageSize: 48
				property color outline: root.style.panel.outline
				property color criticalOutline: root.style.accentFg
			}

			// The search panel and the widgets, which cover arbitrary windows too.
			property QtObject dashboard: QtObject {
				property color bg: root.style.notification.bg
			}

			property QtObject trayStatus: QtObject {
				property int iconSize: 16
			}

			property QtObject network: QtObject {
				property color uploadFg: "#a088ffaa"
				property color downloadFg: "#a0ff88aa"
			}
		}

		property real iconOpacity: 0xa0 / 0xff
	}
}
