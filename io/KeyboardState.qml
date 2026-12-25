pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Caps lock and the keyboard layout. Only Hyprland tells the shell about them. Elsewhere `layout`
// stays empty, and caps lock is worked out from the letters that are typed.
Singleton {
	id: root

	property bool capsLock: false
	property string layout: ""

	function refresh() {
		if (Compositor.isHyprland) devices.running = true
	}

	// Call this for each key press where caps lock matters.
	function observe(event: var) {
		if (event.key === Qt.Key_CapsLock) {
			settle.restart()
			return
		}
		const text = event.text
		if (text.length !== 1 || text.toLowerCase() === text.toUpperCase()) return
		capsLock = (text === text.toUpperCase()) !== !!(event.modifiers & Qt.ShiftModifier)
	}

	Connections {
		target: Compositor
		function onRawEvent(event) { if (event.name === "activelayout") root.refresh() }
	}

	// The key press arrives before Hyprland has switched caps lock.
	Timer {
		id: settle
		interval: 50
		onTriggered: root.refresh()
	}

	Process {
		id: devices
		command: ["hyprctl", "-j", "devices"]
		stdout: StdioCollector {
			onStreamFinished: {
				try {
					// Hyprland writes a missing index as a bare `none`.
					const keyboards = JSON.parse(text.replace(/: none(?=,?$)/gm, ": null")).keyboards
					const keyboard = keyboards.find(keyboard => keyboard.main) ?? keyboards[0]
					root.capsLock = keyboards.some(keyboard => keyboard.capsLock)
					root.layout = keyboard?.active_keymap.replace(/^none$/, "") ?? ""
				} catch (error) {
					console.warn(`Couldn't read the keyboard layout: ${error.message}`)
				}
			}
		}
	}
}
