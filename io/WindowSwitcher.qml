pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs

// Alt+Tab on Hyprland. Its keys all arrive as the `window_switcher:*` global shortcuts, so that
// nothing here needs the keyboard. Each switch asks Hyprland for the windows by how recently they
// had the focus.
Singleton {
	id: root

	// The windows to choose from, the most recent first: { address, title, class, width, height, focused }.
	property list<var> windows: []
	property int selectedIndex: -1
	// Whether Alt has been held for long enough to show the windows.
	readonly property bool shown: windows.length > 0 && _held
	property bool _held: false
	// Keys pressed before Hyprland has answered, which take effect once it has: a number of steps,
	// "accept" or "cancel". Null when nothing is being waited for.
	property var _pending: null
	property var _closed: []

	function step(by) {
		if (_pending) _pending.push(by)
		else if (windows.length) selectedIndex = (selectedIndex + by + windows.length) % windows.length
		else _begin(by)
	}

	function accept() {
		if (_pending) _pending.push("accept")
		else if (windows.length) choose(windows[selectedIndex])
	}

	function cancel() {
		if (_pending) _pending.push("cancel")
		else _end()
	}

	function choose(window) {
		_end()
		if (!window.focused) Compositor.focusHyprlandWindow(window.address)
	}

	function _begin(by) {
		_pending = [by]
		_closed = []
		hold.restart()
		request.running = true
	}

	function _end() {
		hold.stop()
		_held = false
		_pending = null
		windows = []
		selectedIndex = -1
	}

	function _receive(text) {
		const keys = _pending
		_pending = null
		if (!keys) return
		try {
			const replies = text.split("\n\n\n").map(reply => JSON.parse(reply))
			const focused = replies[1].address
			windows = replies[0]
				.filter(window => window.mapped && !_closed.includes(Compositor.normalizeAddress(window.address)))
				.sort((a, b) => a.focusHistoryID - b.focusHistoryID)
				.map(window => ({
					address: Compositor.normalizeAddress(window.address),
					title: window.title,
					class: window.class,
					width: window.size[0],
					height: window.size[1],
					focused: window.address === focused,
				}))
		} catch (error) {
			console.warn("[WindowSwitcher] failed to read the windows:", error)
			_end()
			return
		}
		if (!windows.some(window => !window.focused)) {
			_end()
			return
		}
		const first = keys.shift()
		// Going back starts at the far end, and going forward skips the focused window.
		selectedIndex = first < 0 ? windows.length - 1 : windows[0].focused ? 1 : 0
		while (keys.length) {
			const key = keys.shift()
			if (key === "accept") accept()
			else if (key === "cancel") cancel()
			else step(key)
			// The key began another switch, which the rest belong to.
			if (_pending) {
				_pending.push(...keys)
				return
			}
		}
	}

	function _drop(address) {
		if (_pending) _closed.push(address)
		const index = windows.findIndex(window => window.address === address)
		if (index < 0) return
		const rest = windows.filter(window => window.address !== address)
		if (!rest.some(window => !window.focused)) {
			_end()
			return
		}
		windows = rest
		selectedIndex = (index < selectedIndex ? selectedIndex - 1 : selectedIndex) % rest.length
	}

	Timer {
		id: hold
		interval: 150
		onTriggered: root._held = true
	}

	Process {
		id: request
		command: ["hyprctl", "-j", "--batch", "clients ; activewindow"]
		stdout: StdioCollector { onStreamFinished: root._receive(text) }
		// Without hyprctl there is never an answer.
		onRunningChanged: if (!running && root._pending) root._end()
	}

	Connections {
		target: Compositor
		function onRawEvent(event) {
			if (event.name === "closewindow") root._drop(Compositor.normalizeAddress(event.data))
		}
	}

	// The release of Alt doesn't arrive while the session is locked.
	Connections {
		target: SessionLock
		function onLockedChanged() { if (SessionLock.locked) root._end() }
	}
}
