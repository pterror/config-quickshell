import QtQuick
import qs

// Swings back to rest after something was pulled away from it. Add `offset` to the resting
// position, set it while pulling, and call release() to let go.
FrameAnimation {
	id: root

	property real offset: 0
	// Seconds for one swing there and back.
	property real period: 1
	// Seconds until the swings are smaller than `epsilon`, however far it was pulled.
	property real duration: 4
	property real epsilon: 0.1
	// Fires once it is at rest again, with `offset` at 0.
	signal settled()

	property real _pulled: 0

	running: false

	function release() {
		stop()
		_pulled = offset
		if (Config._.reducedMotion || Math.abs(offset) <= epsilon) {
			_settle()
			return
		}
		reset()
		start()
	}

	function _settle() {
		stop()
		offset = 0
		settled()
	}

	onTriggered: {
		const amplitude = _pulled * Math.pow(epsilon / Math.abs(_pulled), elapsedTime / duration)
		if (Math.abs(amplitude) <= epsilon) _settle()
		else offset = amplitude * Math.cos(elapsedTime / period * 2 * Math.PI)
	}
}
