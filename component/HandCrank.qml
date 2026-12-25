import QtQuick
import QtQuick.Controls.impl as ControlsImpl
import qs

// A slider that is turned like a crank. Unlike most, it has no ends by default: `from` and `to`
// are infinite, and it turns forever. A finite one stops it there, at any number of turns.
// `position` and `visualPosition` only mean something between two ends.
ValueControl {
	id: root

	property alias source: handle.source
	// Colors the picture. "transparent" leaves it as it is.
	property color color: Qt.rgba(Config._.style.widget.fg.r, Config._.style.widget.fg.g, Config._.style.widget.fg.b, 1)
	// How far the crank turns for each unit of `value`. Negative turns it the other way.
	// A step is 15° of the crank, so that every range takes a comfortable amount of turning. Without
	// steps, a turn covers the range.
	property real degreesPerUnit: stepSize > 0 ? 15 / stepSize
		: Number.isFinite(to - from) && to !== from ? 360 / (to - from) : 1

	from: -Infinity
	to: Infinity
	stepSize: Number.isFinite(to - from) ? 0 : 15

	implicitWidth: handle.implicitWidth
	implicitHeight: handle.implicitHeight

	ControlsImpl.ColorImage {
		id: handle
		color: root.color
		anchors.fill: parent
		source: Config.imageUrl("hand_crank.svg")
		fillMode: Image.PreserveAspectFit
		rotation: root.value * root.degreesPerUnit
	}

	Rectangle {
		anchors.centerIn: parent
		width: Math.min(parent.width, parent.height)
		height: width
		radius: width / 2
		visible: root.visualFocus
		color: "transparent"
		border.color: Config._.style.glass.borderHover
	}

	TurnArea {
		id: area
		anchors.fill: parent
		cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
		onPressedChanged: root.pressed = pressed
		onTurned: degrees => {
			if (root.degreesPerUnit) root.moveTo(root.value + degrees / root.degreesPerUnit)
		}
	}
}
