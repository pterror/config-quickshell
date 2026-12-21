import QtQuick

Item {
	id: root
	property alias source: handle.source
	property real value: 0
	property real minimumValue: -Infinity
	property real maximumValue: Infinity
	property real degreesPerUnit: 1
	readonly property real position: Math.max(minimumValue, Math.min(maximumValue, value))
	signal moved(real value)

	implicitWidth: handle.implicitWidth
	implicitHeight: handle.implicitHeight

	Image {
		id: handle
		anchors.fill: parent
		fillMode: Image.PreserveAspectFit
		rotation: root.position * root.degreesPerUnit
	}

	MouseArea {
		anchors.fill: parent
		cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
		property real previousAngle: NaN

		onPressed: mouse => previousAngle = pointerAngle(mouse.x, mouse.y)
		onPositionChanged: mouse => {
			if (!pressed) return
			const angle = pointerAngle(mouse.x, mouse.y)
			const lastAngle = previousAngle
			previousAngle = angle
			if (!Number.isFinite(angle) || !Number.isFinite(lastAngle) || !root.degreesPerUnit) return

			const delta = (angle - lastAngle + 540) % 360 - 180
			const value = root.position + delta / root.degreesPerUnit
			const next = Math.max(root.minimumValue, Math.min(root.maximumValue, value))
			if (next !== root.position) root.moved(next)
		}

		function pointerAngle(x: real, y: real): real {
			const dx = x - width / 2
			const dy = y - height / 2
			return Math.hypot(dx, dy) < 6 ? NaN : Math.atan2(dy, dx) * 180 / Math.PI
		}
	}
}
