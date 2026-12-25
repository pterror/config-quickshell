import QtQuick
import qs.io

// A control together with what it drives, both by the names that the configuration uses.
Loader {
	id: root

	// A file name in control/ and one in target/, without `.qml`.
	property string control: ""
	required property string drives
	property var properties: ({})
	property var screen: null
	readonly property bool fellBack: item?.fellBack ?? false

	property var _target: null

	function _load() {
		sourceComponent = null
		_target?.destroy()
		_target = drives ? Controls.createTarget(drives, root, { screen }) : null
		if (_target) sourceComponent = { value: valueInput, button: buttonInput, text: textInput }[_target.kind]
	}

	enabled: _target?.enabled ?? true
	opacity: enabled ? 1 : 0.5
	onDrivesChanged: if (_target) _load()
	onScreenChanged: if (_target) _target.screen = screen
	onLoaded: item.focus = true
	Component.onCompleted: _load()

	Component {
		id: valueInput
		ValueInput {
			control: root.control
			properties: root.properties
			label: root._target.label
			from: root._target.from
			to: root._target.to
			value: root._target.value
			stepSize: root._target.stepSize
			text: root._target.text
			onMoved: root._target.set(value)
		}
	}

	Component {
		id: buttonInput
		ButtonInput {
			control: root.control
			properties: root.properties
			label: root._target.label
			text: root._target.label
			onClicked: root._target.trigger()
		}
	}

	Component {
		id: textInput
		TextFieldInput {
			control: root.control
			properties: root.properties
			label: root._target.label
			text: root._target.text
			onAccepted: root._target.set(text)
		}
	}
}
