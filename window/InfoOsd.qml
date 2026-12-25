import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.io
import qs

// Hold-to-show fullscreen OSD: a very large clock in the center of the focused
// screen, with the people from `timezonesToDisplay.json` grouped by timezone below.
// Driven by the `info_osd:hold` global shortcut (shown on press, hidden on release).
Scope {
	id: root
	readonly property bool shown: Config._.infoOsd.visible

	// `[{ name, timezone }]` from the user's json file, grouped into
	// `[{ timezone, names, offsetMinutes }]` once offsets are known.
	property var people: {
		try { return JSON.parse(timezonesFile.text() || "[]") } catch (e) { return [] }
	}
	readonly property var zoneIds: [...new Set(people.map(person => person.timezone))]
	property var offsets: ({}) // timezone -> UTC offset in minutes
	readonly property int localOffsetMinutes: -Time.time.getTimezoneOffset()
	readonly property var zones: zoneIds
		.filter(zone => offsets[zone] !== undefined)
		.map(zone => ({
			timezone: zone,
			offsetMinutes: offsets[zone],
			names: people.filter(person => person.timezone === zone).map(person => person.name),
		}))
		.sort((a, b) => a.offsetMinutes - b.offsetMinutes)

	FileView {
		id: timezonesFile
		path: Qt.resolvedUrl("../timezonesToDisplay.json")
		printErrors: false
		blockLoading: true
		watchChanges: true
		onFileChanged: reload()
	}

	// QML's JS engine has no tz database, so ask `date` for each zone's current offset.
	// Re-queried on every show so DST transitions are picked up.
	Process {
		id: offsetsProcess
		// NixOS: nix-built glibc only finds the tz database via TZDIR
		command: ["sh", "-c", '[ -z "$TZDIR" ] && [ -d /etc/zoneinfo ] && export TZDIR=/etc/zoneinfo; for tz; do printf "%s %s\\n" "$tz" "$(TZ="$tz" date +%z)"; done', "sh", ...root.zoneIds]
		property var pending: ({})
		onStarted: pending = {}
		stdout: SplitParser {
			onRead: line => {
				const match = line.match(/^(\S+) ([+-])(\d\d)(\d\d)$/)
				if (!match) return
				const sign = match[2] === "-" ? -1 : 1
				offsetsProcess.pending[match[1]] = sign * (Number(match[3]) * 60 + Number(match[4]))
			}
		}
		onExited: root.offsets = pending
	}

	onShownChanged: {
		if (!shown) return
		if (zoneIds.length) offsetsProcess.running = true
		// moved imperatively (like the volume OSD) — binding `screen` to the focused
		// screen segfaults in QWindow::setScreen during config reloads
		const focused = Config.services.compositor.focusedScreen
		if (focused && window.screen?.name !== focused.name) window.screen = focused
	}
	onZoneIdsChanged: if (zoneIds.length) offsetsProcess.running = true

	function zoneTime(offsetMinutes: int): date {
		// A Date whose *local* fields read as the wall-clock time in the target zone.
		return new Date(Number(Time.time) + (offsetMinutes - localOffsetMinutes) * Config._MIN_MS)
	}

	function zoneLabel(timezone: string): string {
		return timezone.split("/").pop().replace(/_/g, " ")
	}

	function relativeOffset(offsetMinutes: int): string {
		const diff = offsetMinutes - localOffsetMinutes
		if (diff === 0) return "local"
		const abs = Math.abs(diff)
		const hours = Math.floor(abs / 60)
		const minutes = abs % 60
		return (diff > 0 ? "+" : "−") + hours + (minutes ? ":" + String(minutes).padStart(2, "0") : "") + "h"
	}

	function dayShift(zoneDate: date): string {
		const local = Time.time
		const a = Date.UTC(zoneDate.getFullYear(), zoneDate.getMonth(), zoneDate.getDate())
		const b = Date.UTC(local.getFullYear(), local.getMonth(), local.getDate())
		const days = Math.round((a - b) / Config._DAY_MS)
		return days > 0 ? "tmrw" : days < 0 ? "yday" : ""
	}

	PanelWindow {
		id: window
		screen: Config.screens.primary
		visible: root.shown || content.opacity > 0
		color: "transparent"
		exclusionMode: ExclusionMode.Ignore
		Component.onCompleted: if (window.WlrLayershell) {
			window.WlrLayershell.namespace = "shell:info-osd"
			window.WlrLayershell.layer = WlrLayer.Overlay
			window.WlrLayershell.keyboardFocus = WlrKeyboardFocus.None
		}
		anchors { top: true; bottom: true; left: true; right: true }
		// purely informational: let all input pass through to whatever is underneath
		mask: Region {}

		Item {
			id: content
			anchors.fill: parent
			opacity: root.shown ? 1 : 0
			Behavior on opacity {
				enabled: !Config._.reducedMotion
				NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
			}

			Rectangle {
				anchors.fill: parent
				color: "#a0000000"
			}

			ColumnLayout {
				anchors.centerIn: parent
				width: parent.width * 0.9
				spacing: window.height * 0.01

				RowLayout {
					Layout.alignment: Qt.AlignHCenter
					spacing: 8

					Text {
						Layout.alignment: Qt.AlignBaseline
						text: Qt.formatTime(Time.time, "h:mm AP").split(" ")[0]
						font.family: Config._.font.family
						font.pixelSize: window.height * 0.16
						font.weight: Font.Light
						font.features: { "tnum": 1 }
						color: Config._.style.primaryFg
					}
					Text {
						Layout.alignment: Qt.AlignBaseline
						text: Qt.formatTime(Time.time, ":ss AP")
						font.family: Config._.font.family
						font.pixelSize: window.height * 0.04
						font.weight: Font.Light
						font.features: { "tnum": 1 }
						color: Config._.style.primaryFg
					}
				}

				Text {
					Layout.alignment: Qt.AlignHCenter
					text: Config.formatDate(Time.time, "dddd, d MMMM yyyy")
					font.family: Config._.font.family
					font.pixelSize: window.height * 0.025
					color: Config._.style.primaryFg
				}

				GridLayout {
					readonly property int cardWidth: 190
					Layout.alignment: Qt.AlignHCenter
					Layout.topMargin: window.height * 0.03
					columns: Math.max(1, Math.min(root.zones.length, Math.floor((parent.width + columnSpacing) / (cardWidth + columnSpacing))))
					columnSpacing: 12
					rowSpacing: 12

					Repeater {
						model: root.zones

						Rectangle {
							id: card
							required property var modelData
							readonly property date zoneDate: root.zoneTime(modelData.offsetMinutes)
							readonly property string shift: root.dayShift(zoneDate)

							Layout.preferredWidth: parent.cardWidth
							Layout.fillHeight: true
							implicitHeight: cardColumn.implicitHeight + 20
							radius: Config._.style.glass.radius
							color: Config._.style.primaryBg
							border.color: Config._.style.glass.border
							border.width: Config._.style.glass.borderWidth

							ColumnLayout {
								id: cardColumn
								anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
								spacing: 0

								RowLayout {
									Layout.alignment: Qt.AlignHCenter
									spacing: 6
									Text {
										text: root.zoneLabel(card.modelData.timezone)
										font.family: Config._.font.family
										font.pixelSize: 14
										color: Config._.style.primaryFg
									}
									Text {
										text: root.relativeOffset(card.modelData.offsetMinutes)
										font.family: Config._.font.family
										font.pixelSize: 14
										color: Config._.style.accentFg
									}
								}
								Text {
									Layout.alignment: Qt.AlignHCenter
									text: Qt.formatTime(card.zoneDate, "h:mm AP") + (card.shift ? " · " + card.shift : "")
									font.family: Config._.font.family
									font.pixelSize: 24
									font.features: { "tnum": 1 }
									color: Config._.style.primaryFg
								}
								Text {
									Layout.fillWidth: true
									Layout.topMargin: 2
									text: card.modelData.names.join(", ")
									wrapMode: Text.Wrap
									horizontalAlignment: Text.AlignHCenter
									font.family: Config._.font.family
									font.pixelSize: 13
									color: Config._.style.primaryFg
								}
							}
						}
					}
				}
			}
		}
	}
}
