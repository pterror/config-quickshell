import QtQuick
import qs

// Shows a color over a light and a dark half, so that its transparency can be seen.
Rectangle {
	id: root

	property color swatchColor: "transparent"
	property color outline: Config._.style.widget.outline

	implicitWidth: 24
	implicitHeight: 24
	radius: Math.min(6, height / 4)
	color: "#ffffff"

	Rectangle {
		anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
		width: parent.width / 2
		topRightRadius: root.radius
		bottomRightRadius: root.radius
		color: "#000000"
	}

	Rectangle {
		anchors.fill: parent
		radius: root.radius
		color: root.swatchColor
		border.color: root.outline
		border.width: 1
	}
}
