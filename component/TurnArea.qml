import QtQuick
import qs
import "../library/Angles.mjs" as Angles

// Turns dragging around a point into rotation. Angles are in degrees and grow clockwise, as
// Item.rotation does.
MouseArea {
	id: root

	property point center: Qt.point(width / 2, height / 2)
	// Nearer to the center than this, in pixels, a small movement would be a large turn.
	property real deadZone: 6
	// Where the pointer is around the center, with 0 to the right. NaN unless it is dragging
	// outside the dead zone.
	property real angle: NaN
	// Fires for each movement, with the shorter way around since the last one.
	signal turned(real degrees)
	// Fires on release with the speed at that moment, as MomentumAnimation.impulse() takes it.
	signal flicked(real speed)

	property real _turnedThisFrame: 0
	property real _frames: 1

	function _follow(event) {
		const x = event.x - center.x
		const y = event.y - center.y
		const next = Math.hypot(x, y) < deadZone ? NaN : Angles.pointerAngle(x, y)
		const degrees = Angles.turn(angle, next)
		angle = next
		if (!degrees) return
		_turnedThisFrame += degrees
		turned(degrees)
	}

	preventStealing: true
	onPressed: event => {
		_turnedThisFrame = 0
		_frames = 1
		_follow(event)
	}
	onPositionChanged: event => { if (pressed) _follow(event) }
	onReleased: {
		angle = NaN
		flicked(_turnedThisFrame / _frames)
	}
	onCanceled: angle = NaN

	FrameAnimation {
		running: root.pressed
		onTriggered: {
			root._turnedThisFrame = 0
			if (frameTime > 0) root._frames = frameTime * Config._.frameRate
		}
	}
}
