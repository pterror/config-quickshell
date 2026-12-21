import QtQuick

Rectangle {
	id: root
	property real strength: 0.4
	property int durationMs: 550
	property real level: 0
	color: "black"
	opacity: level * Math.max(0, Math.min(1, strength))
	visible: opacity > 0

	function trigger() {
		if (durationMs > 0) pulse.restart()
	}

	NumberAnimation {
		id: pulse
		target: root
		property: "level"
		from: 1
		to: 0
		duration: Math.max(0, root.durationMs)
		easing.type: Easing.OutCubic
	}
}
