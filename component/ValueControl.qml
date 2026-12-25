import QtQuick
import QtQuick.Templates as T

// The base for a control that sets a number with gestures of its own, such as a crank. It is a
// Qt Quick Slider without a look, so it has a slider's from, to, value, stepSize, pressed, moved(),
// increase(), and decrease(), and the arrow keys and the wheel work.
//
// Draw it as children or in `contentItem`, set `pressed` while it is being used, and call moveTo()
// for each change.
T.Slider {
	id: root

	// Whether it can be seen, and so whether to animate.
	readonly property bool shown: visible && (Window.window?.visible ?? false)

	// Changes the value as the user, within `from` and `to`. Assigning `value` instead would remove
	// the caller's binding, and the control would stop following what it controls.
	function moveTo(next: real) {
		if (!Number.isFinite(next)) return
		if (snapMode !== T.Slider.NoSnap && stepSize > 0 && Number.isFinite(from))
			next = from + Math.round((next - from) / stepSize) * stepSize
		next = Math.max(Math.min(from, to), Math.min(Math.max(from, to), next))
		if (next === value) return
		write.value = next
		write.start()
		moved()
	}

	function _step(event: var, direction: int) {
		const before = value
		if (direction > 0) increase()
		else decrease()
		if (value !== before) moved()
		event.accepted = true
	}

	wheelEnabled: true
	onPressedChanged: if (pressed) forceActiveFocus(Qt.MouseFocusReason)

	// The slider handles the other two arrow keys itself.
	Keys.onUpPressed: event => _step(event, 1)
	Keys.onDownPressed: event => _step(event, -1)

	// Animations write a property without removing its binding.
	PropertyAction {
		id: write
		target: root
		property: "value"
	}

	// Keeps the slider's own dragging, which goes by the position along its length, from
	// answering presses that the control doesn't take.
	MouseArea {
		anchors.fill: parent
		z: -1
	}
}
