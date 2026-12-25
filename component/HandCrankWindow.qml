import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
	id: root
	property alias source: crank.source
	property alias crankOpacity: crank.opacity
	property alias from: crank.from
	property alias to: crank.to
	property alias value: crank.value
	property alias stepSize: crank.stepSize
	property alias degreesPerUnit: crank.degreesPerUnit
	readonly property alias pressed: crank.pressed
	signal moved()

	function increase() { crank.increase() }
	function decrease() { crank.decrease() }

	WlrLayershell.layer: WlrLayer.Bottom
	exclusionMode: ExclusionMode.Ignore
	color: "transparent"
	anchors { left: true; top: true }
	implicitWidth: crank.implicitWidth
	implicitHeight: crank.implicitHeight

	HandCrank {
		id: crank
		anchors.fill: parent
		onMoved: root.moved()
	}
}
