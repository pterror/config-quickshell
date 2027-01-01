import QtQuick
import QtQuick.Layouts
import qs.io
import qs.component
import qs

// Stopwatch with centisecond display and lap times. The state lives in TimerStore.
DashboardWidget {
	id: root
	customizeText: true
	contentMargins: 4
	implicitWidth: 240
	readonly property int lapRowHeight: Math.max(20, Math.ceil(lapMetrics.height))
	readonly property real controlsHeight: elapsedLabel.implicitHeight + buttons.implicitHeight + content.spacing
	readonly property int visibleLapRows: Math.min(laps.length, 4)
	// Saved with the size it belongs to.
	readonly property int lapRowsAtResize: _instance?.lapRowsAtResize ?? 0
	extraHeightAfterResize: Math.max(0, lapRowsHeight(visibleLapRows) - lapRowsHeight(lapRowsAtResize))
	defaultTextSize: 21
	minimumContentWidth: Math.max(implicitWidth, Math.max(elapsedLabel.implicitWidth, buttons.implicitWidth) + 2 * contentMargins)
	minimumContentHeight: controlsHeight + contentMargins * 2
		+ (visibleLapRows > 0 ? content.spacing + lapRowHeight : 0)
	preferredContentHeight: Math.max(92, controlsHeight + contentMargins * 2)
		+ lapRowsHeight(visibleLapRows)
	resizeExtras: ({ lapRowsAtResize: visibleLapRows })

	readonly property var stopwatch: TimerStore.stopwatch(instanceId)
	readonly property bool running: stopwatch.startedAt > 0
	readonly property real elapsedMs: TimerStore.stopwatchElapsedMs(stopwatch, now)
	readonly property list<var> laps: stopwatch.laps
	property real now: Date.now()

	onStopwatchChanged: now = Date.now()

	function lapRowsHeight(rows: int): real {
		return rows > 0 ? content.spacing + rows * lapRowHeight : 0
	}

	function reset() {
		TimerStore.resetStopwatch(instanceId)
		if (lapRowsAtResize > 0) Config.widgetHistory.ignore(() =>
			Config.updateWidgetInstance(instanceId, { lapRowsAtResize: 0 }))
	}

	function formatMs(ms: real): string {
		const total = Math.max(0, ms)
		const m = Math.floor(total / 60000)
		const s = Math.floor((total % 60000) / 1000)
		const cs = Math.floor((total % 1000) / 10)
		const pad = (n, len) => String(n).padStart(len ?? 2, "0")
		return pad(m) + ":" + pad(s) + "." + pad(cs)
	}

	FontMetrics {
		id: lapMetrics
		font.family: Config._.font.family
		font.pointSize: root.partSize("laps", root.configuredTextSize(Config._.style.widget.fontSize) - 1)
	}

	Timer {
		interval: 31 // ~30fps is plenty for a centisecond display
		running: root.running
		repeat: true
		onTriggered: root.now = Date.now()
	}

	ColumnLayout {
		id: content
		anchors.fill: parent
		spacing: 4

		WidgetText {
			id: elapsedLabel
			widget: root
			widgetPart: "time"
			defaultColor: Config._.style.panel.fg
			text: root.formatMs(root.elapsedMs)
			font.bold: true
		}

		RowLayout {
			id: buttons
			Layout.alignment: Qt.AlignHCenter
			spacing: 4

			StopwatchButton {
				widget: root
				widgetPart: "buttons"
				uiText: root.running ? "Stop" : "Start"
				onClicked: root.running ? TimerStore.stopStopwatch(root.instanceId) : TimerStore.startStopwatch(root.instanceId)
			}
			StopwatchButton {
				widget: root
				widgetPart: "buttons"
				uiText: "Lap"
				enabled: root.running
				onClicked: TimerStore.lapStopwatch(root.instanceId)
			}
			StopwatchButton {
				widget: root
				widgetPart: "buttons"
				uiText: "Reset"
				enabled: !root.running
				onClicked: root.reset()
			}
		}

		Item {
			Layout.fillHeight: true
			visible: root.laps.length === 0
		}

		ListView {
			Layout.fillWidth: true
			Layout.fillHeight: true
			Layout.minimumHeight: root.lapRowHeight
			Layout.preferredHeight: root.visibleLapRows * root.lapRowHeight
			clip: true
			model: root.laps
			visible: root.laps.length > 0

			delegate: RowLayout {
				id: lapRow
				required property var modelData
				required property int index
				width: ListView.view.width
				height: root.lapRowHeight

				WidgetText {
					widget: root
					widgetPart: "lapNumbers"
					defaultSize: lapMetrics.font.pointSize
					defaultColor: Config._.style.panel.accent
					text: "#" + (lapRow.ListView.view.count - lapRow.index)
				}
				Item { Layout.fillWidth: true }
				WidgetText {
					widget: root
					widgetPart: "laps"
					defaultSize: root.configuredTextSize(Config._.style.widget.fontSize) - 1
					defaultColor: Config._.style.panel.fg
					text: root.formatMs(lapRow.modelData)
				}
			}
		}
	}
}
