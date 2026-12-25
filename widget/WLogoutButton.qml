import QtQuick
import Quickshell

Item {
	id: root
	required property string command
	required property string text
	required property string icon
	property var keybind: null
	// Detached, so the command outlives a shell reload or exit.
	function exec() { Quickshell.execDetached(["sh", "-c", root.command]) }
}
