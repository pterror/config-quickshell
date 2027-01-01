import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs
import qs.io
import qs.io.search
import "../../library/Holidays.mjs" as Holidays
import "../../library/Speech.mjs" as Speech

// Describes every setting in the settings window: where it is, what to call it, and which control
// edits it. A setting that nothing in the shell reads is left out until something does.
//
// A section holds groups, and a group holds rows. A row has:
//   path      the setting, as Config takes it
//   type      toggle, text, alphabet, speechFormat, holidays, secret, number, optionalNumber, choice, font, color, path, folders,
//             or patterns
//   label, help, keywords
//   choices   for a choice, a list of { label, value } or the name of a list below
//   from, to, step, decimals, unit, slider   for numbers
//   off, on, switchLabel   for an optionalNumber, the value that means "none", the value to start
//             from, and what its switch does
//   needs     a switch that has to be on for this one to matter
// A group may be `collapsed` until it is opened, and the group marked `palette` holds the colors that
// others follow.
// A row that sets several paths has `paths` with `read` and `write` instead of `path`.
QtObject {
	id: root

	readonly property var valueControls: Controls.choices("value", qsTr("Plain bar"))

	readonly property var sections: [_general, _wallpaper, _motion, _workspaces, _notifications, _lock, _colors, _shape, _launcher, _troubleshooting]

	// row ID -> row, where the ID is the row's first path.
	readonly property var rows: {
		const rows = {}
		for (const section of sections) {
			for (const group of section.groups) {
				for (const row of group.rows) rows[row.id] = Object.assign({ section, group }, row)
			}
		}
		return rows
	}

	// The setting each default follows, including settings that aren't listed because they only
	// pass a value on. It repeats the bindings in ConfigBase, which can't be read back.
	readonly property var follows: ({
		"style.rectangle.bg": "style.highlightBg",
		"style.textSelection.bg": "style.selectionBg",
		"style.widget.fg": "style.primaryFg",
		"style.widget.bg": "style.secondaryBg",
		"style.widget.accent": "style.accentFg",
		"style.widget.outline": "style.glass.border",
		"style.button.fg": "style.widget.fg",
		"style.button.bg": "style.primaryBg",
		"style.button.accent": "style.accentFg",
		"style.button.hoverBg": "style.widget.hoverBg",
		"style.button.outline": "style.widget.outline",
		"style.tooltip.fg": "style.button.fg",
		"style.tooltip.bg": "style.button.bg",
		"style.tooltip.outline": "style.button.outline",
		"style.window.fg": "style.widget.fg",
		"style.window.bg": "style.widget.bg",
		"style.window.accent": "style.widget.accent",
		"style.window.hoverBg": "style.widget.hoverBg",
		"style.window.outline": "style.widget.outline",
		"style.panel.fg": "style.window.fg",
		"style.panel.bg": "style.window.bg",
		"style.panel.accent": "style.window.accent",
		"style.panel.hoverBg": "style.window.hoverBg",
		"style.panel.outline": "style.window.outline",
		"style.visualizer.barsBg": "style.rectangle.bg",
		"style.greeter.fg": "style.secondaryFg",
		"style.activateLinux.fg": "style.secondaryFg",
		"style.dashboard.bg": "style.notification.bg",
		"style.notification.outline": "style.panel.outline",
		"style.notification.criticalOutline": "style.accentFg",
		"style.widget.border": "style.glass.borderWidth",
		"style.window.border": "style.glass.borderWidth",
		"style.hBar.border": "style.widget.border",
		"style.window.radius": "style.glass.radius",
		"style.hBar.radius": "style.glass.radius",
		"style.panel.radius": "style.widget.radius",
		"style.panel.innerRadius": "style.panel.radius",
		"style.panel.margins": "style.widget.margins",
		"style.hBar.margins": "style.widget.margins",
		"style.barItem.margins": "style.button.margins",
		"debugFlags.debugRectangles": "debug",
	})

	// The nearest listed setting that `path` takes its value from right now, or null.
	function source(path: string): var {
		while (follows[path] && !Config.isChosen(path)) {
			path = follows[path]
			if (rows[path]) return rows[path]
		}
		return null
	}

	// The listed settings that change along with `path` right now.
	function followers(path: string): var {
		const found = []
		for (const [follower, parent] of Object.entries(follows)) {
			if (parent !== path || Config.isChosen(follower)) continue
			if (rows[follower]) found.push(rows[follower])
			found.push(...followers(follower))
		}
		return found
	}

	function search(text: string): var {
		const words = text.toLowerCase().split(/\s+/).filter(Boolean)
		const matches = []
		for (const section of sections) {
			for (const group of section.groups) {
				const found = group.rows.filter(row => {
					const terms = [row.label, row.help, row.keywords, row.id, group.title, section.label,
						Config.speak(row.label), Config.speak(group.title ?? ""), Config.speak(section.label)].join(" ").toLowerCase()
					const extra = words.filter(word => !terms.includes(word))
					if (!extra.length) return true
					const options = typeof row.choices === "string" ? root[row.choices] : row.choices
					return options?.some(option => {
						const text = (option.label + " " + option.value).toLowerCase()
						return extra.every(word => text.includes(word))
					}) ?? false
				})
				if (!found.length) continue
				matches.push({
					title: group.title ? qsTr("%1 › %2").arg(section.label).arg(group.title) : section.label,
					rows: found,
				})
			}
		}
		return matches
	}

	// The colors of the palette, to offer in the color picker.
	readonly property var palette: _colors.groups[0].rows
		.filter(row => row.type === "color").map(row => Config.get(row.path))

	readonly property var screens: Quickshell.screens.map(screen => ({
		label: qsTr("%1 (%2 × %3)").arg(screen.name).arg(screen.width).arg(screen.height),
		value: screen.name,
	}))

	readonly property var holidayRegions: [
		{ label: qsTr("Automatic (%1)").arg(Config.holidayData.regions[Config.automaticHolidayRegion]?.[0] ?? qsTr("global")), value: "" },
		{ label: qsTr("Global"), value: "global" },
		...Holidays.choices(Config.holidayData),
	]

	readonly property var dateLocales: [{ label: qsTr("The system's"), value: "" }].concat([
		"ar_EG", "bg_BG", "ca_ES", "cs_CZ", "da_DK", "de_AT", "de_CH", "de_DE", "el_GR", "en_AU", "en_CA", "en_GB",
		"en_IE", "en_IN", "en_NZ", "en_US", "en_ZA", "es_ES", "es_MX", "et_EE", "fa_IR", "fi_FI", "fr_CA", "fr_FR",
		"he_IL", "hi_IN", "hr_HR", "hu_HU", "id_ID", "it_IT", "ja_JP", "ko_KR", "lt_LT", "lv_LV", "nb_NO", "nl_NL",
		"pl_PL", "pt_BR", "pt_PT", "ro_RO", "ru_RU", "sk_SK", "sl_SI", "sr_RS", "sv_SE", "th_TH", "tr_TR", "uk_UA",
		"vi_VN", "zh_CN", "zh_TW",
	].map(name => {
		const locale = Qt.locale(name)
		return { label: qsTr("%1 (%2)").arg(locale.nativeLanguageName).arg(locale.nativeTerritoryName), value: name }
	}))

	readonly property var networkInterfaces: _interfaces.text().split("\n")
		.map(line => /^\s*([^\s:]+):/.exec(line)?.[1]).filter(name => name && name !== "lo")
		.map(name => ({ label: name, value: name }))

	readonly property FileView _interfaces: FileView { path: "/proc/net/dev"; blockLoading: true }

	readonly property var _shaderLabels: ({
		full_spectrum_cyber_masked: qsTr("Full spectrum cyber, still behind the shape"),
		full_spectrum_cyber: qsTr("Full spectrum cyber, moving with the shape"),
		hdri: qsTr("A picture"),
	})

	readonly property var shaders: {
		const choices = []
		for (let i = 0; i < _shaderFiles.count; ++i) {
			const name = _shaderFiles.get(i, "fileName").replace(/\.frag\.qsb$/, "")
			const words = name.replace(/_/g, " ")
			choices.push({ label: _shaderLabels[name] ?? words[0].toUpperCase() + words.slice(1), value: name })
		}
		return choices
	}

	readonly property FolderListModel _shaderFiles: FolderListModel {
		folder: Config.url("shader")
		nameFilters: ["*.frag.qsb"]
		showDirs: false
	}

	readonly property var searchEngines: SearchProviders.providers
		.filter(provider => provider.enginePrefix !== undefined)
		.map(provider => ({ label: provider.engine, value: provider.enginePrefix }))

	readonly property var _pictures: [qsTr("Pictures (*.png *.jpg *.jpeg *.webp *.svg *.gif *.bmp)"), qsTr("All files (*)")]

	function _section(id: string, label: string, groups: var): var {
		for (const group of groups) {
			for (const row of group.rows) row.id = row.path ?? row.paths[0]
		}
		return { id, label, groups }
	}

	readonly property var _general: _section("general", qsTr("General"), [
		{ title: qsTr("Shell text"), rows: [
			{ path: "name", type: "text", label: qsTr("Your name"), help: qsTr("Used in the greeting on the desktop.") },
			{ path: "activateLinux.name", type: "text", label: qsTr("System name"),
				help: qsTr("The name in the “Activate” message in the corner of the desktop."), keywords: "watermark linux" },
			{ path: "greeter.speech", type: "choice", label: qsTr("Speech style"),
				choices: Speech.voices(Config.speechStyle).map(style => ({ value: style.value, label: style.label })),
				help: qsTr("Changes labels, buttons, hints and greetings throughout the shell. Choose Plain for the original wording."),
				keywords: "speech anime dere uwu ermagherd royal decree accents phonetic spelling stammer Hiberno-English patwa jamaica African American Vernacular English AAE" },
			{ path: "greeter.letterCase", type: "choice", label: qsTr("Letter case"),
				choices: Speech.cases.map(item => ({ value: item.value, label: item.label })),
				help: qsTr("Applied after the speech style. Choose Uppercase for classic LOLCAT or Ermahgerd."),
				keywords: "capital letters upper lower alternating" },
			{ path: "greeter.alphabet", type: "choice", label: qsTr("Unicode alphabet"),
				choices: Speech.alphabets.map(item => ({ value: item.value, label: item.transform ? item.label + " · " + item.transform("Aa 09") : item.label })),
				help: qsTr("Applied after letter case. Pick Original to restore ordinary letters and digits."),
				keywords: "glyphs fancy font fullwidth" },
			{ path: "greeter.glyphs", type: "alphabet", label: qsTr("Custom alphabet"),
				help: qsTr("Choose Custom alphabet above. Paste 26 characters for both cases, 52 for A–Z then a–z, or 62 to include 0–9 at the end."),
				keywords: "unicode mapping letters digits" },
			{ path: "greeter.speechFormat", type: "speechFormat", label: qsTr("Custom format"),
				help: qsTr("Choose Custom above to apply it. Use {text} for the original, {upper} for capitals or {lolcat|upper} to combine styles. You can use more than one token."),
				keywords: "format template pattern prefix suffix catchphrase" },
		] },
		{ title: qsTr("Holiday greetings"), collapsed: true, rows: [
			{ path: "greeter.region", type: "choice", choices: "holidayRegions", label: qsTr("Holiday region"),
				help: qsTr("Automatic uses the date locale and local time zone. If you’ve edited the list, reset Dates and messages to load the selected region’s defaults."),
				keywords: "country state province territory calendar" },
			{ path: "greeter.holidays", type: "holidays", label: qsTr("Dates and messages"),
				help: qsTr("Moving holidays show this year’s date. Use MM-DD for a yearly greeting or YYYY-MM-DD for a single date. Leave the style override blank to use the generated text.") },
		] },
		{ title: qsTr("Screens and widgets"), rows: [
			{ path: "screens.primary", type: "choice", choices: "screens", label: qsTr("Main screen"),
				help: qsTr("Where the bars and widgets go."), keywords: "monitor display primary" },
			{ path: "widgetsAcrossAllScreens", type: "toggle", label: qsTr("Widgets on every screen"),
				help: qsTr("Otherwise only the main screen has them."), keywords: "monitor display" },
			{ path: "widgets.mode", type: "choice", label: qsTr("Where your widgets sit"), keywords: "overlay background",
				choices: [
					{ label: qsTr("Over windows, when opened"), value: "overlay" },
					{ label: qsTr("On the desktop, always"), value: "background" },
				] },
		] },
		{ title: qsTr("Bar"), rows: [
			{ path: "bar.settingsButton", type: "toggle", label: qsTr("Settings button in the bar") },
		] },
		{ title: qsTr("Dates and times"), rows: [
			{ path: "dateLocale", type: "choice", choices: "dateLocales", label: qsTr("Language and format"), keywords: "locale region week calendar clock",
				help: qsTr("For dates and times, and the first day of the week.") },
		] },
		{ title: qsTr("Programs, sound, and network"), rows: [
			{ path: "terminal", type: "text", label: qsTr("Terminal"), help: qsTr("The command that runs terminal apps opened from the launcher.") },
			{ path: "controls.volume", type: "choice", choices: "valueControls", label: qsTr("Volume control"),
				help: qsTr("In the volume controls of the bar and of widgets."), keywords: "audio sound crank game" },
			{ path: "controls.microphone", type: "choice", choices: "valueControls", label: qsTr("Microphone control"), keywords: "audio sound crank game" },
			{ path: "network.interface_", type: "choice", choices: "networkInterfaces", label: qsTr("Network interface to measure"),
				help: qsTr("Used by the speed meters when the active connection can't be detected."), keywords: "ethernet wifi speed" },
		] },
	])

	readonly property var _wallpaper: _section("wallpaper", qsTr("Wallpaper"), [
		{ title: "", rows: [
			{ paths: ["crankableVideo.enabled", "crankableImage.enabled"], type: "choice", label: qsTr("Wallpaper"),
				keywords: "background hand crank video picture",
				read: () => Config._.crankableVideo.enabled ? "video" : Config._.crankableImage.enabled ? "crank" : "picture",
				write: value => ({ "crankableVideo.enabled": value === "video", "crankableImage.enabled": value === "crank" }),
				choices: [
					{ label: qsTr("Picture, or your 3D scene"), value: "picture" },
					{ label: qsTr("Picture you turn with a crank"), value: "crank" },
					{ label: qsTr("Video you power with a crank"), value: "video" },
				] },
			{ path: "wallpapers.folder", type: "path", folder: true, label: qsTr("Picture folder"),
				help: qsTr("Each screen shows a picture from here, and a different one each day."), keywords: "background image" },
			{ path: "wallpapers.nightBrightness", type: "number", from: 0, to: 1, step: 0.05, decimals: 2, label: qsTr("Background brightness at night"),
				help: qsTr("Of the plain color behind the 3D model. 1 keeps it as by day."), keywords: "dim dark 3d model" },
			{ path: "wallpapers.formats", type: "patterns", label: qsTr("Files to use from the folder"),
				help: qsTr("Separate patterns with commas, such as *.jpg, *.png. A single * allows every file."), keywords: "extension type" },
		] },
		{ title: qsTr("Picture with a crank"), rows: [
			{ path: "crankableImage.showCrank", type: "toggle", label: qsTr("Show the crank"),
				help: qsTr("The picture keeps its angle when the crank is hidden.") },
			{ path: "crankableImage.control", type: "choice", choices: "valueControls", label: qsTr("Turn it with"), keywords: "crank control game" },
			{ path: "crankableImage.opacity", type: "number", from: 0.05, to: 1, step: 0.05, decimals: 2, label: qsTr("Crank opacity") },
			{ path: "crankableImage.minimumAngle", type: "optionalNumber", off: null, on: -180, from: -3600, to: 0, step: 15, unit: "°",
				label: qsTr("Stop when turning back"), switchLabel: qsTr("Stop at an angle") },
			{ path: "crankableImage.maximumAngle", type: "optionalNumber", off: null, on: 180, from: 0, to: 3600, step: 15, unit: "°",
				label: qsTr("Stop when turning forward"), switchLabel: qsTr("Stop at an angle") },
		] },
		{ title: qsTr("Video with a crank"), rows: [
			{ path: "crankableVideo.source", type: "path", asUrl: true, placeholder: qsTr("Bundled video"),
				filters: [qsTr("Videos (*.mp4 *.mkv *.webm *.mov *.avi)"), qsTr("All files (*)")], label: qsTr("Video file") },
			{ path: "crankableVideo.muted", type: "toggle", label: qsTr("Mute the video"), keywords: "sound audio" },
			{ path: "crankableVideo.chargeSecondsPerTurn", type: "number", from: 0.5, to: 30, step: 0.5, decimals: 1, unit: qsTr("s"),
				label: qsTr("Playback per turn"), help: qsTr("How long the video plays for each full turn of the crank.") },
			{ path: "crankableVideo.capacitySeconds", type: "number", from: 1, to: 120, step: 1, decimals: 1, unit: qsTr("s"),
				label: qsTr("Most playback stored"), help: qsTr("Turning the crank further than this adds nothing.") },
			{ path: "crankableVideo.effectsSource", type: "path", filters: [qsTr("QML files (*.qml)")], placeholder: qsTr("None"),
				label: qsTr("Video effects file"), help: qsTr("A QML file that reacts to the crank, such as preset/pterror/CrankVideoEffects.qml.") },
		] },
		{ title: qsTr("Bouncing picture"), note: qsTr("Hidden while motion is reduced."), rows: [
			{ path: "bouncingMaskedShader.mask", type: "path", asUrl: true, filters: _pictures, label: qsTr("Shape"),
				help: qsTr("The effect fills the solid parts of this picture."), keywords: "image crewmate among us dvd mask" },
			{ path: "bouncingMaskedShader.opacity", type: "number", from: 0, to: 1, step: 0.05, decimals: 2, label: qsTr("Opacity"),
				help: qsTr("0 hides it.") },
			{ path: "bouncingMaskedShader.maskHeight", type: "optionalNumber", off: -1, on: 208, from: 16, to: 2000, step: 8, unit: qsTr("px"),
				label: qsTr("Height"), switchLabel: qsTr("Set the height"), help: qsTr("Off keeps the picture's proportions.") },
			{ path: "bouncingMaskedShader.maskWidth", type: "optionalNumber", off: -1, on: 208, from: 16, to: 2000, step: 8, unit: qsTr("px"),
				label: qsTr("Width"), switchLabel: qsTr("Set the width"), help: qsTr("Off keeps the picture's proportions.") },
			{ path: "bouncingMaskedShader.velocityX", type: "number", from: 0, to: 2000, step: 16, unit: qsTr("px/s"), label: qsTr("Sideways speed") },
			{ path: "bouncingMaskedShader.velocityY", type: "number", from: 0, to: 2000, step: 16, unit: qsTr("px/s"), label: qsTr("Up and down speed") },
			{ path: "bouncingMaskedShader.shader", type: "choice", choices: "shaders", label: qsTr("Effect"), keywords: "shader" },
			{ path: "bouncingMaskedShader.channel0", type: "path", asUrl: true, filters: _pictures, label: qsTr("Picture for the effect"),
				help: qsTr("Fills the shape when the effect is “A picture”."), keywords: "image channel" },
			{ path: "bouncingMaskedShader.speed", type: "number", from: 0, to: 10, step: 0.1, decimals: 2, label: qsTr("Effect speed"),
				help: qsTr("1 is normal speed.") },
			{ path: "bouncingMaskedShader.timeMod", type: "number", slider: false, from: 0, to: 86400, step: 10, unit: qsTr("s"),
				label: qsTr("Restart the effect after"), help: qsTr("0 never restarts it.") },
		] },
	])

	readonly property var _motion: _section("motion", qsTr("Motion"), [
		{ title: "", rows: [
			{ path: "reducedMotion", type: "toggle", label: qsTr("Reduce motion"), keywords: "animation accessibility",
				help: qsTr("Stops decorative animation, such as the spinning processor ring and the bouncing picture.") },
			{ path: "frameRate", type: "number", from: 10, to: 240, step: 10, label: qsTr("Processor ring speed"), keywords: "fps frame rate cpu spin",
				help: qsTr("Higher makes the ring on the desktop spin faster as the processor gets busier.") },
		] },
		{ title: qsTr("Buttons"), rows: [
			{ path: "style.button.animationDuration", type: "number", from: 0, to: 1000, step: 25, unit: qsTr("ms"), label: qsTr("Length of small animations"),
				help: qsTr("Fades, switches, and pop-ups.") },
			{ path: "style.button.pressedScale", type: "number", from: 0.5, to: 1, step: 0.05, decimals: 2, label: qsTr("Button size while pressed"),
				help: qsTr("1 keeps the full size.") },
			{ path: "style.button.pressedScaleSpeed", type: "number", from: 0.5, to: 20, step: 0.5, decimals: 1, label: qsTr("Speed of the press animation") },
		] },
		{ title: qsTr("Tooltips"), rows: [
			{ path: "style.tooltip.delay", type: "number", from: 0, to: 5000, step: 100, unit: qsTr("ms"), label: qsTr("Wait before showing") },
			{ path: "style.tooltip.timeout", type: "number", from: 500, to: 30000, step: 500, unit: qsTr("ms"), label: qsTr("Hide after") },
		] },
	])

	readonly property var _workspaces: _section("workspaces", qsTr("Workspaces"), [
		{ title: "", rows: [
			{ path: "workspaceCount", type: "number", from: 1, to: 20, step: 1, label: qsTr("Workspaces to always show"),
				help: qsTr("The bar, the overview, and widgets include empty ones up to this number.") },
		] },
		{ title: qsTr("Workspaces overview"), rows: [
			{ path: "workspacesOverview.showSpecial", type: "toggle", label: qsTr("Include special workspaces"), keywords: "scratchpad hyprland" },
			{ path: "workspacesOverview.livePreviews", type: "toggle", label: qsTr("Live window previews"),
				help: qsTr("Off shows each window as it was when the overview opened.") },
		] },
		{ title: qsTr("Preview widgets"), note: qsTr("For widgets where you haven't chosen this on the widget itself."), rows: [
			{ path: "liveWorkspacePreviews", type: "toggle", label: qsTr("Live workspace previews") },
			{ path: "liveWindowPreviews", type: "toggle", label: qsTr("Live window previews") },
		] },
	])

	readonly property var _notifications: _section("notifications", qsTr("Notifications"), [
		{ title: "", rows: [
			{ path: "notifications.doNotDisturb", type: "toggle", label: qsTr("Do not disturb"), keywords: "quiet silence popup",
				help: qsTr("Holds back pop-ups, except critical ones. They still go to the history.") },
			{ path: "notifications.popupDuration", type: "number", from: 1000, to: 60000, step: 500, unit: qsTr("ms"), label: qsTr("Hide pop-ups after"),
				help: qsTr("Unless the app sets a time itself. Critical ones stay until you dismiss them."), keywords: "timeout duration" },
			{ path: "style.notification.imageSize", type: "number", from: 16, to: 96, step: 4, unit: qsTr("px"), label: qsTr("Picture size"), keywords: "avatar profile image" },
			{ path: "notifications.historyLimit", type: "number", from: 0, to: 1000, step: 10, label: qsTr("Notifications to keep in the history") },
			{ path: "style.notification.width", type: "number", from: 200, to: 800, step: 10, unit: qsTr("px"), label: qsTr("Pop-up width"), keywords: "size" },
		] },
	])

	readonly property var _lock: _section("lock", qsTr("Lock screen"), [
		{ title: "", rows: [
			{ path: "lock.beforeSleep", type: "toggle", label: qsTr("Lock before sleep"), keywords: "suspend hibernate",
				help: qsTr("Covers the screens before the computer suspends or hibernates.") },
		] },
		{ title: qsTr("Unlocking"), note: qsTr("Typing your password and pressing Enter always unlocks."), rows: [
			{ path: "lock.input", type: "path", filters: [qsTr("QML files (*.qml)")], placeholder: qsTr("Password field"),
				label: qsTr("What to unlock with"), keywords: "game toy input password",
				help: qsTr("A QML file that works like a text field, or a game that works like a button.") },
			{ path: "lock.win", type: "choice", label: qsTr("Winning a game"), keywords: "toy password",
				choices: [
					{ label: qsTr("Brings up the password field"), value: "password" },
					{ label: qsTr("Unlocks without a password"), value: "unlock" },
				] },
		] },
		{ title: qsTr("Password check"), collapsed: true, rows: [
			{ path: "lock.pamService", type: "text", label: qsTr("PAM service"), keywords: "authentication",
				help: qsTr("A file in /etc/pam.d. One that doesn't take your password locks you out, so try it with lock-preview.qml first.") },
		] },
	])

	readonly property var _colors: _section("colors", qsTr("Colors"), [
		{ title: qsTr("Palette"), palette: true, note: qsTr("Other colors follow these unless you choose them yourself."), rows: [
			{ path: "style.primaryFg", type: "color", label: qsTr("Text and icons"), keywords: "foreground" },
			{ path: "style.secondaryFg", type: "color", label: qsTr("Faint text"), help: qsTr("The desktop greeting, empty workspaces, and unavailable menu items.") },
			{ path: "style.accentFg", type: "color", label: qsTr("Accent"), help: qsTr("Selected tabs, the current workspace, and clock hands.") },
			{ path: "style.dashboard.bg", type: "color", label: qsTr("Search and widgets"), keywords: "background launcher" },
			{ path: "style.secondaryBg", type: "color", label: qsTr("Panels"), keywords: "background" },
			{ path: "style.primaryBg", type: "color", label: qsTr("Buttons and fields"), keywords: "background" },
			{ path: "style.primaryHoverBg", type: "color", label: qsTr("Switches that are on"), help: qsTr("Also tray menu items under the pointer."), keywords: "background toggle" },
			{ path: "style.widget.hoverBg", type: "color", label: qsTr("Under the pointer"), keywords: "hover background" },
			{ path: "style.highlightBg", type: "color", label: qsTr("Highlight"), help: qsTr("The selected launcher result and the sound visualizer."), keywords: "background" },
			{ path: "style.selectionBg", type: "color", label: qsTr("Selected text"), keywords: "background" },
			{ path: "backgroundOpacity", type: "number", from: 0, to: 1, step: 0.05, decimals: 2, label: qsTr("Strength of the selected text color"),
				help: qsTr("Only for the default color. One you choose has its own opacity."), keywords: "background transparency" },
			{ path: "windows.opacity", type: "number", from: 0, to: 1, step: 0.05, decimals: 2, label: qsTr("Background opacity of this window"), keywords: "transparent transparency settings" },
			{ path: "style.glass.border", type: "color", label: qsTr("Outlines"), keywords: "border" },
			{ path: "style.glass.borderHover", type: "color", label: qsTr("Outline of the control in use"), keywords: "focus hover border" },
			{ path: "style.glass.shadowColor", type: "color", label: qsTr("Shadows"), help: qsTr("Also dims the screen behind the launcher.") },
		] },
		{ title: qsTr("Bar"), collapsed: true, rows: [
			{ path: "moreTransparency", type: "toggle", label: qsTr("Clear item backgrounds"), help: qsTr("Bar items get a background only under the pointer."), keywords: "transparency" },
			{ path: "style.barItem.bg", type: "color", label: qsTr("Item background") },
			{ path: "style.barItem.hoverBg", type: "color", label: qsTr("Item under the pointer") },
			{ path: "style.bar.bg", type: "color", label: qsTr("Bar background") },
			{ path: "style.bar.outline", type: "color", label: qsTr("Bar outline") },
			{ path: "style.bar.shadow", type: "color", label: qsTr("Bottom bar shadow") },
			{ path: "style.network.uploadFg", type: "color", label: qsTr("Upload meter") },
			{ path: "style.network.downloadFg", type: "color", label: qsTr("Download meter") },
		] },
		{ title: qsTr("Widgets and fields"), collapsed: true, rows: [
			{ path: "style.widget.fg", type: "color", label: qsTr("Text") },
			{ path: "style.widget.bg", type: "color", label: qsTr("Background") },
			{ path: "style.widget.accent", type: "color", label: qsTr("Accent") },
			{ path: "style.widget.outline", type: "color", label: qsTr("Outline") },
			{ path: "style.textSelection.bg", type: "color", label: qsTr("Text selected in a field") },
		] },
		{ title: qsTr("Buttons"), collapsed: true, rows: [
			{ path: "style.button.fg", type: "color", label: qsTr("Text") },
			{ path: "style.button.bg", type: "color", label: qsTr("Background") },
			{ path: "style.button.hoverBg", type: "color", label: qsTr("Under the pointer") },
			{ path: "style.button.accent", type: "color", label: qsTr("Selected tab") },
			{ path: "style.button.outline", type: "color", label: qsTr("Outline"), help: qsTr("Shows once buttons have an outline width.") },
		] },
		{ title: qsTr("Panels"), note: qsTr("The launcher, widget cards, and lists that drop down."), collapsed: true, rows: [
			{ path: "style.panel.fg", type: "color", label: qsTr("Text") },
			{ path: "style.panel.bg", type: "color", label: qsTr("Background") },
			{ path: "style.panel.accent", type: "color", label: qsTr("Accent") },
			{ path: "style.panel.hoverBg", type: "color", label: qsTr("Calendar day under the pointer") },
			{ path: "style.panel.outline", type: "color", label: qsTr("Outline") },
		] },
		{ title: qsTr("Pop-ups and tooltips"), collapsed: true, rows: [
			{ path: "style.window.bg", type: "color", label: qsTr("Pop-up background") },
			{ path: "style.window.outline", type: "color", label: qsTr("Pop-up outline") },
			{ path: "style.tooltip.fg", type: "color", label: qsTr("Tooltip text") },
			{ path: "style.tooltip.bg", type: "color", label: qsTr("Tooltip background") },
			{ path: "style.tooltip.outline", type: "color", label: qsTr("Tooltip outline") },
		] },
		{ title: qsTr("Desktop"), collapsed: true, rows: [
			{ path: "style.greeter.fg", type: "color", label: qsTr("Greeting") },
			{ path: "style.activateLinux.fg", type: "color", label: qsTr("“Activate” message") },
			{ path: "style.visualizer.barsBg", type: "color", label: qsTr("Sound visualizer and processor ring") },
		] },
		{ title: qsTr("Workspaces overview"), collapsed: true, rows: [
			{ path: "style.workspacesOverview.bg", type: "color", label: qsTr("Background") },
			{ path: "style.workspacesOverview.specialOutline", type: "color", label: qsTr("Special workspaces") },
		] },
		{ title: qsTr("Notifications"), collapsed: true, rows: [
			{ path: "style.notification.bg", type: "color", label: qsTr("Pop-up background") },
			{ path: "style.notification.outline", type: "color", label: qsTr("Pop-up outline") },
			{ path: "style.notification.criticalOutline", type: "color", label: qsTr("Outline of critical pop-ups") },
		] },
		{ title: qsTr("Log-out menu"), collapsed: true, rows: [
			{ path: "style.wLogout.bg", type: "color", label: qsTr("Background") },
			{ path: "style.wLogout.buttonBg", type: "color", label: qsTr("Button") },
			{ path: "style.wLogout.buttonHoverBg", type: "color", label: qsTr("Button under the pointer") },
		] },
	])

	readonly property var _shape: _section("shape", qsTr("Text and shape"), [
		{ title: qsTr("Text"), rows: [
			{ path: "font.family", type: "font", label: qsTr("Font") },
			{ path: "style.widget.fontSize", type: "number", from: 6, to: 24, step: 1, unit: qsTr("pt"), label: qsTr("Text size"), keywords: "font" },
		] },
		{ title: qsTr("Icons"), rows: [
			{ path: "style.icon.size", type: "number", from: 16, to: 96, step: 4, unit: qsTr("px"), label: qsTr("App icons"),
				help: qsTr("In the launcher, at three quarters of this size, and in the workspaces overview.") },
			{ path: "style.iconButton.size", type: "number", from: 16, to: 64, step: 2, unit: qsTr("px"), label: qsTr("Icon buttons") },
			{ path: "style.trayStatus.iconSize", type: "number", from: 8, to: 28, step: 1, unit: qsTr("px"), label: qsTr("Bar icons") },
			{ path: "iconOpacity", type: "number", from: 0.1, to: 1, step: 0.05, decimals: 2, label: qsTr("Bar icon opacity") },
		] },
		{ title: qsTr("Rounded corners"), rows: [
			{ path: "style.glass.radius", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Bars and pop-ups"), keywords: "radius" },
			{ path: "style.widget.radius", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Widgets and fields"), keywords: "radius",
				help: qsTr("Panels are twice as round.") },
			{ path: "style.button.radius", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Buttons"), keywords: "radius" },
			{ path: "style.rectangle.radius", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Meters and visualizer bars"), keywords: "radius" },
		] },
		{ title: qsTr("Spacing"), rows: [
			{ path: "style.widget.margins", type: "number", from: 0, to: 24, step: 1, unit: qsTr("px"), label: qsTr("Widgets and fields"), keywords: "margin padding",
				help: qsTr("Panels use twice this.") },
			{ path: "style.button.margins", type: "number", from: 0, to: 24, step: 1, unit: qsTr("px"), label: qsTr("Buttons"), keywords: "margin padding" },
			{ path: "style.popup.gap", type: "number", from: 0, to: 48, step: 1, unit: qsTr("px"), label: qsTr("Between a button and its pop-up"), keywords: "margin gap" },
			{ path: "style.visualizer.gap", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Between visualizer bars"), keywords: "gap" },
			{ path: "style.mediaPlayer.controlsGap", type: "number", from: 0, to: 48, step: 1, unit: qsTr("px"), label: qsTr("Between parts of the media controls"), keywords: "gap player" },
			{ path: "style.mediaPlayer.controlGap", type: "number", from: 0, to: 48, step: 1, unit: qsTr("px"), label: qsTr("Between media buttons"), keywords: "gap player" },
		] },
		{ title: qsTr("Outline width"), rows: [
			{ path: "style.glass.borderWidth", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Widgets, bars, and pop-ups"), keywords: "border" },
			{ path: "style.button.border", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Buttons"), keywords: "border" },
			{ path: "style.workspacesOverview.specialBorder", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Special workspaces"), keywords: "border" },
		] },
		{ title: qsTr("Shadows"), rows: [
			{ path: "style.glass.shadowBlur", type: "number", from: 0, to: 1, step: 0.05, decimals: 2, label: qsTr("Softness") },
			{ path: "style.glass.shadowVerticalOffset", type: "number", from: -32, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Down") },
			{ path: "style.glass.shadowHorizontalOffset", type: "number", from: -32, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Right") },
		] },
		{ title: qsTr("Exceptions"), note: qsTr("Sizes that follow the ones above unless you choose them."), collapsed: true, rows: [
			{ path: "style.panel.radius", type: "number", from: 0, to: 64, step: 1, unit: qsTr("px"), label: qsTr("Panel corners"), keywords: "radius" },
			{ path: "style.panel.innerRadius", type: "number", from: 0, to: 64, step: 1, unit: qsTr("px"), label: qsTr("Volume pop-up fill corners"), keywords: "radius" },
			{ path: "style.window.radius", type: "number", from: 0, to: 64, step: 1, unit: qsTr("px"), label: qsTr("Pop-up corners"), keywords: "radius" },
			{ path: "style.hBar.radius", type: "number", from: 0, to: 32, step: 1, unit: qsTr("px"), label: qsTr("Bar corners"), keywords: "radius" },
			{ path: "style.panel.margins", type: "number", from: 0, to: 48, step: 1, unit: qsTr("px"), label: qsTr("Panel spacing"), keywords: "margin padding" },
			{ path: "style.hBar.margins", type: "number", from: 0, to: 24, step: 1, unit: qsTr("px"), label: qsTr("Bar spacing"), keywords: "margin padding" },
			{ path: "style.barItem.margins", type: "number", from: 0, to: 24, step: 1, unit: qsTr("px"), label: qsTr("Bar item spacing"), keywords: "margin padding" },
			{ path: "style.widget.border", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Widget outline"), keywords: "border" },
			{ path: "style.window.border", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Pop-up outline"), keywords: "border" },
			{ path: "style.hBar.border", type: "number", from: 0, to: 8, step: 1, unit: qsTr("px"), label: qsTr("Bar outline"), keywords: "border" },
		] },
	])

	readonly property var _launcher: _section("launcher", qsTr("Launcher"), [
		{ title: qsTr("Bar"), rows: [
			{ path: "launcher.barButton", type: "toggle", label: qsTr("Search button in the bar") },
		] },
		{ title: qsTr("What to search"), rows: [
			...SearchProviders.providers.filter(provider => provider.available).map(provider => ({
				path: "launcher." + provider.settingKey,
				type: "toggle",
				label: provider.settingsLabel,
				order: provider.order,
			})),
			{ path: "launcher.files", type: "toggle", label: qsTr("Files"), order: 50 },
			{ path: "launcher.currencyConversions", type: "toggle", label: qsTr("Currency conversions"), order: 100 },
			{ path: "launcher.weather", type: "toggle", label: qsTr("Weather and locations"), order: 110 },
			{ path: "launcher.stockLinks", type: "toggle", label: qsTr("Stock quotes and links"), order: 120 },
			{ path: "launcher.domainLinks", type: "toggle", label: qsTr("Website addresses"), order: 130, keywords: "domain links" },
			{ path: "launcher.domainSuggestions", type: "toggle", needs: "launcher.domainLinks", label: qsTr("Suggest addresses made from words"),
				help: qsTr("Such as instagr.am for “instagram”."), order: 140, keywords: "domain" },
		].sort((a, b) => a.order - b.order) },
		{ title: qsTr("Files"), rows: [
			{ path: "launcher.fileFolder", type: "folders", needs: "launcher.files", label: qsTr("Folders to search"),
				help: qsTr("One per line. Empty searches Desktop, Documents, Downloads, and the top level of your home folder.") },
			{ path: "launcher.fileDepth", type: "optionalNumber", needs: "launcher.files", off: -1, on: 12, from: 0, to: 100, step: 1,
				label: qsTr("How many folders deep"), switchLabel: qsTr("Limit the depth"), help: qsTr("0 searches only the folders themselves.") },
			{ path: "launcher.fileShowHidden", type: "toggle", needs: "launcher.files", label: qsTr("Include hidden files") },
		] },
		{ title: qsTr("Web, weather, and stocks"), rows: [
			{ path: "launcher.webSearchEngine", type: "choice", choices: "searchEngines", label: qsTr("Search engine for “web”"),
				help: qsTr("Used when a search starts with “web”.") },
			{ path: "launcher.defaultCity", type: "text", needs: "launcher.weather", label: qsTr("City for the weather"),
				placeholder: qsTr("Guessed from your connection"), help: qsTr("Used when you type “weather” without a city.") },
			{ path: "launcher.stockApiKey", type: "secret", needs: "launcher.stockLinks", label: qsTr("Twelve Data API key"),
				placeholder: qsTr("Optional"), help: qsTr("Shows stock prices in the launcher. Saved in config.json."),
				link: { label: qsTr("Get a key"), url: "https://twelvedata.com/" } },
		] },
		{ title: qsTr("Slackware packages"), collapsed: true, rows: [
			{ path: "launcher.slackpkgIndex", type: "path", label: qsTr("Slackpkg index file"), keywords: "slackware package",
				help: qsTr("Package search is offered when this file exists.") },
		] },
	])

	readonly property var _troubleshooting: _section("troubleshooting", qsTr("Troubleshooting"), [
		{ title: "", rows: [
			{ path: "debug", type: "toggle", label: qsTr("Debug mode"), help: qsTr("Logs which wallpapers are chosen, and outlines tabbed panels.") },
			{ path: "debugFlags.debugRectangles", type: "toggle", label: qsTr("Outline tabbed panels"), },
		] },
	])
}
