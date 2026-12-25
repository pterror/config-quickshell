import QtQuick
import QtQuick.Layouts
import qs.component
import qs

// Stopwatch with millisecond display and lap times.
DashboardWidget {
	id: root
	customizeText: true
	contentMargins: 4
	implicitWidth: 240
	readonly property int lapRowHeight: Math.max(20, Math.ceil(lapMetrics.height))
	readonly property real controlsHeight: elapsedLabel.implicitHeight + buttons.implicitHeight + content.spacing
	readonly property int visibleLapRows: Math.min(laps.length, 4)
	property int lapRowsAtResize: 0
	extraHeightAfterResize: Math.max(0, lapRowsHeight(visibleLapRows) - lapRowsHeight(lapRowsAtResize))
	minimumContentWidth: implicitWidth
	minimumContentHeight: controlsHeight + contentMargins * 2
		+ (visibleLapRows > 0 ? content.spacing + lapRowHeight : 0)
	preferredContentHeight: Math.max(92, controlsHeight + contentMargins * 2)
		+ lapRowsHeight(visibleLapRows)
	onResizeCommitted: lapRowsAtResize = visibleLapRows

	property real startTime: 0
	property real accumulatedMs: 0
	property real elapsedMs: 0
	property bool running: false
	property list<var> laps: []

	function lapRowsHeight(rows: int): real {
		return rows > 0 ? content.spacing + rows * lapRowHeight : 0
	}

	function start() {
		startTime = Date.now()
		running = true
	}

	function stop() {
		accumulatedMs = elapsedMs
		running = false
	}

	function reset() {
		running = false
		accumulatedMs = 0
		elapsedMs = 0
		lapRowsAtResize = 0
		laps = []
	}

	function lap() {
		if (!running) return
		laps = [elapsedMs].concat(laps)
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
		font.pointSize: root.configuredTextSize() - 1
	}

	Timer {
		interval: 31 // ~30fps is plenty for a centisecond display
		running: root.running
		repeat: true
		onTriggered: root.elapsedMs = root.accumulatedMs + (Date.now() - root.startTime)
	}

	ColumnLayout {
		id: content
		anchors.fill: parent
		spacing: 4

		Text {
			id: elapsedLabel
			Layout.alignment: Qt.AlignHCenter
			text: root.formatMs(root.elapsedMs)
			color: root.configuredColor("textColor", Config._.style.panel.fg)
			font.family: Config._.font.family
			font.pointSize: root.configuredTextSize(21)
			font.bold: true
		}

		RowLayout {
			id: buttons
			Layout.alignment: Qt.AlignHCenter
			spacing: 4

			StopwatchButton {
				text: root.running ? "Stop" : "Start"
				onClicked: root.running ? root.stop() : root.start()
			}
			StopwatchButton {
				text: "Lap"
				enabled: root.running
				onClicked: root.lap()
			}
			StopwatchButton {
				text: "Reset"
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

				Text {
					text: "#" + (lapRow.ListView.view.count - lapRow.index)
					color: Config._.style.panel.accent
					font: lapMetrics.font
				}
				Item { Layout.fillWidth: true }
				Text {
					text: root.formatMs(lapRow.modelData)
					color: root.configuredColor("textColor", Config._.style.panel.fg)
					font: lapMetrics.font
				}
			}
		}
	}
}
