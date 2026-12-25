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
	minimumContentWidth: implicitWidth
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: root.running ? 64 : 88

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
		width: parent.width
		anchors.top: parent.top
		anchors.left: parent.left
		anchors.right: parent.right
		spacing: 2

		Text {
			Layout.alignment: Qt.AlignHCenter
			text: TimerStore.formatDuration(root.remainingMs)
			color: root.finished ? root.flashColor : root.configuredColor("textColor", Config._.style.panel.fg)
			font.family: Config._.font.family
			font.pointSize: root.configuredTextSize(19)
			font.bold: true
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter
			visible: !root.running
			spacing: 1

			TimerNumberField {
				value: root.hours
				max: 99
				implicitWidth: 28
				implicitHeight: 20
				onValueEdited: v => root.setDuration(v, root.minutes, root.seconds)
			}
			Text { text: ":"; color: root.configuredColor("textColor", Config._.style.panel.fg); font.pointSize: root.configuredTextSize() + 2 }
			TimerNumberField {
				value: root.minutes
				max: 59
				implicitWidth: 28
				implicitHeight: 20
				onValueEdited: v => root.setDuration(root.hours, v, root.seconds)
			}
			Text { text: ":"; color: root.configuredColor("textColor", Config._.style.panel.fg); font.pointSize: root.configuredTextSize() + 2 }
			TimerNumberField {
				value: root.seconds
				max: 59
				implicitWidth: 28
				implicitHeight: 20
				onValueEdited: v => root.setDuration(root.hours, root.minutes, v)
			}
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter
			spacing: 3

			TimerButton {
				text: root.running ? "Pause" : "Start"
				implicitHeight: 24
				onClicked: root.running ? TimerStore.pauseTimer(root.instanceId) : TimerStore.startTimer(root.instanceId)
			}
			TimerButton {
				text: "Reset"
				implicitHeight: 24
				onClicked: TimerStore.resetTimer(root.instanceId)
			}
		}
	}
}
