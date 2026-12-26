pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland as H
import Quickshell.I3 as I
import QtQuick
import qs

Singleton {
	id: root

	readonly property string backend: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
		? "hyprland"
		: ((Quickshell.env("SWAYSOCK") || Quickshell.env("I3SOCK")) ? "i3" : "unknown")
	readonly property bool isHyprland: backend === "hyprland"
	readonly property bool isI3: backend === "i3"
	readonly property var backendHandle: isHyprland ? H.Hyprland : (isI3 ? I.I3 : null)

	readonly property var focusedMonitor: backendHandle?.focusedMonitor ?? null
	readonly property var focusedWorkspace: backendHandle?.focusedWorkspace ?? null
	readonly property var monitors: backendHandle?.monitors ?? null
	readonly property var workspaces: backendHandle?.workspaces ?? null
	readonly property var focusedScreen: Quickshell.screens.find(screen => screen.name === focusedMonitor?.name) ?? null

	// The focused window. While the shell itself has the keyboard, as in the launcher, it is the one
	// that had it before. It is null on a workspace where nothing has been focused.
	readonly property var activeToplevel: {
		const toplevel = _focusedToplevel ?? _lastToplevel
		if (!toplevel || !toplevels?.values.includes(toplevel)) return null
		// Hyprland still reports the last window on an empty workspace. A window on a special
		// workspace is shown over the focused one.
		const workspace = toplevel.workspace
		return !workspace || workspace === focusedWorkspace || Config.isSpecialWorkspace(workspace.name) ? toplevel : null
	}
	readonly property var _focusedToplevel: isHyprland ? H.Hyprland.activeToplevel : ToplevelManager.activeToplevel
	property var _lastToplevel: null
	on_FocusedToplevelChanged: if (_focusedToplevel) _lastToplevel = _focusedToplevel
	readonly property var toplevels: isHyprland ? H.Hyprland.toplevels : ToplevelManager.toplevels
	readonly property var workspacesById: {
		const result = {}
		for (const workspace of workspaces?.values ?? [])
			result[workspace.id] = workspace
		return result
	}

	property string submap: ""
	property var overlayAddress: undefined
	property bool isOverlaid: false

	property QtObject activeKeyboardLayout: QtObject {
		property string keyboard: "(unknown)"
		property string layout: "(unknown)"
	}

	signal configReloaded()
	signal rawEvent(var event)

	function normalizeAddress(address) {
		return String(address ?? "").replace(/^address:/, "").replace(/^0x/i, "")
	}

	// The number a workspace is reached by, which is negative if it only has a name. In Sway and i3,
	// `id` is something else.
	function workspaceNumber(workspace) {
		return isHyprland ? workspace.id : workspace.number
	}

	function focusWorkspace(name) {
		const requested = String(name)
		const workspace = workspaces?.values?.find(value => value.name === requested)
			?? workspaces?.values?.find(value => String(workspaceNumber(value)) === requested)
		if (workspace?.activate) {
			workspace.activate()
			return
		}
		if (isHyprland)
			dispatchHyprland(`workspace ${requested}`, `hl.dsp.focus({ workspace = ${JSON.stringify(requested)} })`)
		else if (isI3)
			I.I3.dispatch(`workspace ${requested}`)
	}

	// Hyprland takes dispatchers in the language of its config file.
	function dispatchHyprland(classic, lua) {
		H.Hyprland.dispatch(H.Hyprland.usingLua ? lua : classic)
	}

	function focusHyprlandWindow(address) {
		const window = `address:0x${normalizeAddress(address)}`
		dispatchHyprland(`focuswindow ${window}`, `hl.dsp.focus({ window = "${window}" })`)
	}

	function focusWorkspaceOnCurrentMonitor(id) {
		focusWorkspace(String(id))
	}

	Connections {
		target: isHyprland ? H.Hyprland : (isI3 ? I.I3 : null)
		function onRawEvent(event) {
			root.rawEvent(event)
		}
	}

	// Outside Hyprland, windows don't tell their workspace. If none has the focus soon after a switch,
	// the last one was left behind.
	onFocusedWorkspaceChanged: if (!isHyprland) settle.restart()

	Timer {
		id: settle
		interval: 100
		onTriggered: root._lastToplevel = root._focusedToplevel
	}
}
