import Quickshell
import QtQuick
import QtQuick.Effects
import qs

// See VProgressBarWindow.qml — same frosted-glass OSD pill treatment, horizontal.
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
	implicitWidth: 240
	implicitHeight: 64

	HProgressBar {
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
