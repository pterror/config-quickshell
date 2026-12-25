import Quickshell
import QtQuick
import QtQuick.Effects
import qs

// Volume/brightness OSD: frosted-glass pill with a soft drop shadow (the 8px
// margin below gives the shadow room to render without being clipped by the
// window's own surface bounds).
FadingWindow {
	id: root
	property alias from: progressBar.from
	property alias to: progressBar.to
	property alias value: progressBar.value
	property alias stepSize: progressBar.stepSize
	readonly property alias pressed: progressBar.pressed
	property alias animationVelocity: progressBar.animationVelocity
	signal moved()

	function increase() { progressBar.increase() }
	function decrease() { progressBar.decrease() }

	color: "transparent"
	implicitWidth: 64
	implicitHeight: 240

	VProgressBar {
		id: progressBar
		anchors { fill: parent; margins: 8 }
		stepSize: 0.05
		onMoved: root.moved()

		layer.enabled: true
		layer.effect: MultiEffect {
			shadowEnabled: true
			shadowColor: Config._.style.glass.shadowColor
			shadowBlur: Config._.style.glass.shadowBlur
			shadowVerticalOffset: Config._.style.glass.shadowVerticalOffset
			shadowHorizontalOffset: Config._.style.glass.shadowHorizontalOffset
			blurEnabled: false
		}
	}
}
