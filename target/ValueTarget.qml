import QtQuick

// The base for a number that a control can drive. `value` follows it, and `function set(value)`
// changes it.
QtObject {
	readonly property string kind: "value"
	// What it is, such as "Volume".
	property string label: ""
	property real from: 0
	property real to: 1
	property real value: 0
	// A comfortable small change, which decides how far cranks turn.
	property real stepSize: 0
	// The value as text, for controls that show one.
	property string text: ""
	property bool enabled: true
	// The screen the control is on, for what each screen has its own of.
	property var screen: null
}
