pragma Singleton

import QtQuick
import Quickshell
import qs

// Alerts the user once, with a desktop notification and a sound, when a timer runs out or
// an event comes due. The shell root has to reference this singleton: the widgets don't
// exist while the overlay is closed.
Singleton {
	id: root

	// Something that came due while the shell was off or the machine was asleep is still
	// alerted this long afterwards.
	readonly property real lateLimitMs: 60 * 60 * 1000

	readonly property var pending: TimerStore.unalertedTimers.map(timer => ({
		at: timer.endsAt,
		title: qsTr("Timer finished"),
		body: qsTr("%1 timer, ended %2").arg(TimerStore.formatDuration(timer.durationMs))
			.arg(Config.formatTime(new Date(timer.endsAt), Locale.ShortFormat)),
		markAlerted: () => TimerStore.markTimerAlerted(timer.id),
	})).concat(EventStore.unalertedEvents.map(event => ({
		at: event.when,
		title: event.title,
		body: qsTr("Due %1").arg(Config.formatDateTime(new Date(event.when), Locale.ShortFormat)),
		markAlerted: () => EventStore.markAlerted(event.id),
	})))

	function check() {
		const now = Date.now()
		const due = pending.filter(entry => entry.at <= now)
		// Saved first, so that a reload during the alert can't repeat it.
		due.forEach(entry => entry.markAlerted())
		const recent = due.filter(entry => now - entry.at <= lateLimitMs)
		if (recent.length > 0) playSound()
		recent.forEach(entry => notify(entry.title, entry.body))
		schedule()
	}

	function schedule() {
		const wait = Math.min(...pending.map(entry => entry.at)) - Date.now()
		// Capped because timers stand still during suspend and ignore clock changes.
		checkTimer.interval = Math.max(1, Math.min(wait, 1000))
	}

	// Does nothing in a session without a notification server.
	function notify(title: string, body: string) {
		Quickshell.execDetached(["busctl", "--user", "--quiet", "call", "--",
			"org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications",
			"Notify", "susssasa{sv}i", "Quickshell", "0", "", title, body, "0", "0", "-1"])
	}

	function playSound() {
		sound.active = false
		sound.active = true
	}

	onPendingChanged: schedule()

	Timer {
		id: checkTimer
		running: root.pending.length > 0
		repeat: true
		onTriggered: root.check()
	}

	// Loaded for each alert, so that it plays on the current default output, and from its
	// own file, so that a system without Qt Multimedia only loses the sound.
	LazyLoader {
		id: sound
		source: Config.url("component/AlertSound.qml")
	}

	Connections {
		target: sound.item
		function onFinished() { Qt.callLater(() => sound.active = false) }
	}
}
