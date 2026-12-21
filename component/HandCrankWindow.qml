import Quickshell
import Quickshell.Wayland
import QtQuick
import qs

PanelWindow {
	id: root
	property alias source: crank.source
	property alias crankOpacity: crank.opacity
	property alias value: crank.value
	property alias minimumValue: crank.minimumValue
	property alias maximumValue: crank.maximumValue
	property alias degreesPerUnit: crank.degreesPerUnit
	signal moved(real value)

	WlrLayershell.layer: WlrLayer.Bottom
	exclusionMode: ExclusionMode.Ignore
	color: "transparent"
	anchors { left: true; top: true }
	implicitWidth: crank.implicitWidth
	implicitHeight: crank.implicitHeight

	HandCrank {
		id: crank
		anchors.fill: parent
		source: Config.imageUrl("hand_crank.svg")
		onMoved: value => root.moved(value)
	}
}
