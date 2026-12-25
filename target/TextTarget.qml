import QtQuick

// The base for a text that a control can drive. `text` follows it, and `function set(text)` is
// called once the user accepts a new one.
QtObject {
	readonly property string kind: "text"
	// What it is, such as "Your name".
	property string label: ""
	property string text: ""
	property bool enabled: true
	// The screen the control is on, for what each screen has its own of.
	property var screen: null
}
