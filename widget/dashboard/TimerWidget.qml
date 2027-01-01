import QtQuick
import QtQuick.Layouts
import qs.io
import qs.component
import qs

// Countdown timer. Set H:M:S while it isn't running, then start/pause/reset. Flashes once
// it reaches zero. The state lives in TimerStore, and DueAlerts alerts when it runs out.
DashboardWidget {
	id: root
	customizeText: true
	contentMargins: 4
	implicitWidth: 192
	defaultTextSize: 19
	minimumContentWidth: Math.max(implicitWidth, content.implicitWidth + 2 * contentMargins)
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: content.implicitHeight + 2 * contentMargins

	readonly property var timer: TimerStore.timer(instanceId)
	readonly property bool running: timer.endsAt > 0 && !finished
	readonly property bool finished: timer.endsAt > 0 && remainingMs <= 0
	readonly property real remainingMs: TimerStore.timerRemainingMs(timer, now)
	property real now: Date.now()

	readonly property int hours: Math.floor(timer.durationMs / 3600000)
	readonly property int minutes: Math.floor(timer.durationMs / 60000) % 60
	readonly property int seconds: Math.floor(timer.durationMs / 1000) % 60

	function setDuration(hours: int, minutes: int, seconds: int) {
		TimerStore.setTimerDuration(instanceId, (hours * 3600 + minutes * 60 + seconds) * 1000)
	}

	onTimerChanged: now = Date.now()

	Timer {
		interval: 100
		running: root.running
		repeat: true
		onTriggered: root.now = Date.now()
	}

	property color flashColor: Config._.style.panel.fg
	SequentialAnimation {
		running: root.finished
		loops: Animation.Infinite
		ColorAnimation { target: root; property: "flashColor"; to: Config._.style.panel.accent; duration: 400 }
		ColorAnimation { target: root; property: "flashColor"; to: Config._.style.panel.fg; duration: 400 }
	}

	ColumnLayout {
		id: content
		width: parent.width
		anchors.top: parent.top
		anchors.left: parent.left
		anchors.right: parent.right
		spacing: 2

		WidgetText {
			id: remaining
			widget: root
			widgetPart: "time"
			defaultColor: Config._.style.panel.fg
			text: TimerStore.formatDuration(root.remainingMs)
			font.bold: true

			Binding on color {
				when: root.finished
				value: root.flashColor
			}
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter
			visible: !root.running
			spacing: 1

			// Minutes and seconds past 59 carry over.
			TimerNumberField {
				value: root.hours
				widget: root
				widgetPart: "fields"
				Accessible.name: qsTr("Hours")
				onMoved: root.setDuration(value, root.minutes, root.seconds)
			}
			WidgetText { widget: root; widgetPart: "fields"; defaultSize: Config._.style.widget.fontSize + 2; text: ":" }
			TimerNumberField {
				value: root.minutes
				widget: root
				widgetPart: "fields"
				Accessible.name: qsTr("Minutes")
				onMoved: root.setDuration(root.hours, value, root.seconds)
			}
			WidgetText { widget: root; widgetPart: "fields"; defaultSize: Config._.style.widget.fontSize + 2; text: ":" }
			TimerNumberField {
				value: root.seconds
				widget: root
				widgetPart: "fields"
				Accessible.name: qsTr("Seconds")
				onMoved: root.setDuration(root.hours, root.minutes, value)
			}
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter
			spacing: 3

			TimerButton {
				widget: root
				widgetPart: "buttons"
				uiText: root.running ? "Pause" : "Start"
				onClicked: root.running ? TimerStore.pauseTimer(root.instanceId) : TimerStore.startTimer(root.instanceId)
			}
			TimerButton {
				widget: root
				widgetPart: "buttons"
				uiText: "Reset"
				onClicked: TimerStore.resetTimer(root.instanceId)
			}
		}
	}
}
