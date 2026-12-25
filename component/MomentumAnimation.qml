import QtQuick
import qs

// Moves `value` by a velocity that dies down. Velocities are in units per frame at `frameRate`,
// whatever the real frame rate is.
FrameAnimation {
	running: true
	property real value: 0
	property real velocity: 0
	property real newVelocity: 0
	property real momentum: -1
	property real momentumUp: momentum !== -1 ? momentum : 0
	property real momentumDown: momentum !== -1 ? momentum : 0.2
	property int frameRate: Config._.frameRate
	// How many frames at `frameRate` the last real one took.
	readonly property real frames: frameTime * frameRate
	property real momentumUpFrame: Math.pow(momentumUp, frameTime)
	property real momentumDownFrame: Math.pow(momentumDown, frameTime)
	property real epsilon: 0.01
	property var processValue: x => x

	function impulse(value: real) { newVelocity += value }
	function stop() { velocity = 0; newVelocity = 0 }

	onTriggered: {
		// The first frame after a start has no length.
		if (!(frameTime > 0)) return
		if (velocity === 0 && newVelocity === 0) {
			value = processValue(value, frameTime)
			return
		}
		// With momentumUp, a drag builds up speed over its frames, so what each of them adds can't
		// depend on how many there are. Without it, an impulse is the new speed.
		if (momentumUp > 0) newVelocity /= frames
		if (Math.abs(newVelocity) < epsilon) newVelocity = 0
		if (Math.abs(velocity) < epsilon) velocity = 0
		velocity = Math.abs(newVelocity) > Math.abs(velocity)
			? velocity * momentumUpFrame + newVelocity * (1 - momentumUpFrame)
			: velocity * momentumDownFrame + newVelocity * (1 - momentumDownFrame)
		newVelocity = 0
		value = processValue(value + velocity * frames, frameTime)
	}
}
