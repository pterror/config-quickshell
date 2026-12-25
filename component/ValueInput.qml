import QtQuick

// A slider whose control can be chosen. Use it like a Qt Quick Slider, and bind `control` to a
// setting:
//
//   ValueInput {
//       control: Config._.controls.volume
//       value: audio.volume
//       onMoved: audio.setVolume(value)
//   }
ControlLoader {
	id: root

	property real from: 0
	property real to: 1
	property real value: 0
	property real stepSize: 0
	readonly property bool pressed: item?.pressed ?? false
	// Shown by controls that have room for it, such as BarSlider.
	property string text: ""
	signal moved()

	kind: "value"
	members: ["from", "to", "value", "stepSize", "pressed", "moved"]
	// A bar can't show a range without ends.
	plain: Number.isFinite(to - from) ? bar : crank

	function increase() { _step(1) }
	function decrease() { _step(-1) }

	function _step(direction: int) {
		if (!item) return
		if (direction > 0) item.increase()
		else item.decrease()
		_take()
	}

	function _take() {
		write.value = item.value
		write.start()
	}

	// The range goes first, because the control keeps the value within it.
	function _show() {
		if (!item) return
		item.from = from
		item.to = to
		if (stepSize > 0) item.stepSize = stepSize
		if (item.value !== value) item.value = value
	}

	onAttached: {
		const current = item
		_show()
		if (item.text !== undefined) item.text = Qt.binding(() => root.text)
		item.moved.connect(() => {
			if (item !== current) return
			// A plain slider makes nonsense of a range without ends.
			if (!Number.isFinite(item.value)) {
				item.value = value
				return
			}
			_take()
			moved()
		})
	}
	onFromChanged: _show()
	onToChanged: _show()
	onStepSizeChanged: _show()
	onValueChanged: _show()

	Component { id: bar; BarSlider {} }
	Component { id: crank; HandCrank {} }

	// Animations write a property without removing its binding.
	PropertyAction {
		id: write
		target: root
		property: "value"
	}
}
