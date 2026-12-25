import QtQuick
import QtQuick.Templates as T
import qs

T.Slider {
	id: root
	property alias text: meter.text
	property alias reservePercentage: meter.reservePercentage

	padding: 0
	implicitWidth: implicitBackgroundWidth
	implicitHeight: implicitBackgroundHeight
	wheelEnabled: true

	background: BarMeter {
		id: meter
		fraction: root.position
		animateFill: false

		Rectangle {
			anchors.fill: parent
			z: 1
			visible: root.visualFocus
			radius: Config._.style.rectangle.radius
			color: "transparent"
			border.color: Config._.style.glass.borderHover
		}
	}
}
