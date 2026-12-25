import QtQuick
import QtQuick.Templates as T

// The base for a control that makes something happen after more than a press, such as a game.
// To its caller it is a Qt Quick Button: clicked() fires when it is won, and canceled() when it is
// lost. It isn't based on one because a button also reports a click for any tap and for the space
// key, which would win the game.
T.Control {
	id: root

	// What it does, such as "Close the window".
	property string text
	// Whether it is being played.
	property bool pressed: false
	signal clicked()
	signal canceled()

	// Whether it can be seen, and so whether to animate.
	readonly property bool shown: visible && (Window.window?.visible ?? false)

	focusPolicy: Qt.StrongFocus
	onPressedChanged: if (pressed) forceActiveFocus(Qt.MouseFocusReason)
	Accessible.role: Accessible.Button
	Accessible.name: text
}
