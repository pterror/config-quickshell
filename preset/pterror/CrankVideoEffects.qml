import QtQuick
import qs.component

// An example for `crankableVideo.effectsSource`, which can name any QML file whose root is an Item
// with `required property QtObject video`. It can read `video.power.fraction` and
// `video.power.remainingSeconds`, and `video.crankMoved(deltaDegrees)` reports each signed movement
// of the crank.
Item {
	id: root
	required property QtObject video
	property real flickerStrength: 0.4
	property real warningStrength: 0.25
	property real warningThreshold: 0.25
	readonly property real powerLeft: video.power.fraction
	readonly property bool aboveWarningThreshold: powerLeft > warningThreshold

	Connections {
		target: root.video
		function onCrankMoved(deltaDegrees) { flicker.trigger() }
	}

	onAboveWarningThresholdChanged: if (!aboveWarningThreshold) warning.trigger()

	BrightnessFlicker {
		id: flicker
		anchors.fill: parent
		strength: root.flickerStrength * (1 - root.powerLeft)
	}

	DimmingPulse {
		id: warning
		anchors.fill: parent
		strength: root.warningStrength * (1 - root.powerLeft)
	}
}
