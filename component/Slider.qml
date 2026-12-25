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
			color: Config._.style.widget.bg
			border.width: Config._.style.widget.border
			border.color: Config._.style.widget.outline

			Rectangle {
				width: root.handle.x + root.handle.width / 2
				height: parent.height
				radius: parent.radius
				color: Config._.style.widget.accent
			}
		}
	}

	handle: Rectangle {
		x: root.visualPosition * (root.width - width)
		y: (root.height - height) / 2
		width: 16
		height: 16
		radius: 8
		// Opaque, so that the track doesn't show through.
		color: root.pressed ? Qt.lighter(_fill, 1.15) : _fill
		readonly property color _fill: Qt.rgba(Config._.style.widget.accent.r, Config._.style.widget.accent.g, Config._.style.widget.accent.b, 1)
		border.width: root.visualFocus ? 2 : 1
		border.color: root.visualFocus ? Config._.style.glass.borderHover : Config._.style.widget.outline
	}

	HoverHandler { cursorShape: Qt.PointingHandCursor }
}
