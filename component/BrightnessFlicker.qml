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
		if (durationMs > 0 && !flicker.running) flicker.start()
	}

	SequentialAnimation {
		id: flicker
		PropertyAction { target: root; property: "level"; value: 1 }
		NumberAnimation {
			target: root
			property: "level"
			to: 0
			duration: Math.round(root.durationMs * 0.26)
			easing.type: Easing.OutQuad
		}
		PauseAnimation { duration: Math.round(root.durationMs * 0.42) }
		PropertyAction { target: root; property: "level"; value: 0.65 }
		NumberAnimation {
			target: root
			property: "level"
			to: 0
			duration: Math.round(root.durationMs * 0.32)
			easing.type: Easing.OutQuad
		}
	}
}
