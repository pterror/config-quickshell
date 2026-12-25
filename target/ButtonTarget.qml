import QtQuick

// The base for something that a control can set off, with `function trigger()`.
QtObject {
	readonly property string kind: "button"
	// What it does, such as "Close the window".
	property string label: ""
	property bool enabled: true
	// The screen the control is on, for what each screen has its own of.
	property var screen: null
}
