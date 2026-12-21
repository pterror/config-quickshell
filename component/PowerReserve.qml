import QtQuick

QtObject {
	id: root
	property real capacitySeconds: 9
	readonly property real remainingSeconds: remainingMs / 1000
	readonly property real fraction: capacityMs > 0 ? Math.min(1, remainingMs / capacityMs) : 0
	readonly property bool powered: remainingMs > 0
	readonly property real capacityMs: Math.max(0, Math.min(2147483647, capacitySeconds * 1000))
	property real remainingMs: 0
	property real deadline: 0

	onCapacityMsChanged: {
		if (expiry?.running) setRemaining(deadline - Date.now())
	}

	function add(seconds: real) {
		if (seconds > 0) setRemaining(Math.max(0, deadline - Date.now()) + seconds * 1000)
	}

	function setRemaining(milliseconds: real) {
		const remaining = Math.max(0, Math.min(capacityMs, milliseconds))
		deadline = remaining > 0 ? Date.now() + remaining : 0
		remainingMs = remaining
		if (remaining > 0) {
			expiry.interval = Math.ceil(remaining)
			expiry.restart()
		} else {
			expiry.stop()
		}
	}

	readonly property Timer expiry: Timer {
		onTriggered: root.setRemaining(0)
	}

	readonly property Timer samplingTimer: Timer {
		interval: 50
		repeat: true
		running: root.expiry.running
		onTriggered: root.remainingMs = Math.max(0, root.deadline - Date.now())
	}
}
