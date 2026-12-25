import QtQuick
import QtQuick.Templates as T
import qs

// A slider with a round handle. BarSlider is the one that fills up like a meter.
T.Slider {
	id: root

	implicitWidth: 176
	implicitHeight: 20
	wheelEnabled: true

	background: Item {
		Rectangle {
			anchors.left: parent.left
			anchors.right: parent.right
			anchors.verticalCenter: parent.verticalCenter
			height: 6
			radius: 3
			color: "#1cffffff"
			border.width: 1
			border.color: "#26ffffff"

			Rectangle {
				width: root.handle.x + root.handle.width / 2
				height: parent.height
				radius: parent.radius
				color: "#70b2f7ef"
			}
		}
	}

	handle: Rectangle {
		x: root.visualPosition * (root.width - width)
		y: (root.height - height) / 2
		width: 16
		height: 16
		radius: 8
		color: root.pressed ? "#eff7f6" : "#b2f7ef"
		border.width: root.visualFocus ? 2 : 1
		border.color: root.visualFocus ? Config._.style.glass.borderHover : "#30ffffff"
	}

	HoverHandler { cursorShape: Qt.PointingHandCursor }
}
