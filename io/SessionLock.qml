pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.widget
import qs.window
import qs

// Locks the session. The compositor then shows only the surfaces below and gives nothing else any
// input. The shell root has to reference this singleton, so that it listens to logind.
//
// Nothing here unlocks on request. Only `auth` does, see AuthContext.
//
// A config reload hands the lock over to the new instance of this file. That needs `state` to be
// the first child and WlSessionLock to keep its place among the children, because Quickshell matches
// them by position. If `locked` weren't restored by the time WlSessionLock reloads, it would unlock.
Singleton {
	id: root

	readonly property bool locked: state.locked
	// The compositor has confirmed that every screen is covered.
	readonly property alias secure: state.secure

	// Something other than the lock covers the screens, for a moment and for fun.
	readonly property bool curtained: state.curtained
	property Component _curtain: null
	// Waits for Hyprland to allow the lock. If it refuses one, it also ends the shell's connection.
	property bool _waiting: false
	// The shell died while the session was locked, and this is its next run.
	property bool _recovering: false
	// A reload replaced this instance. Quickshell can keep it alive after that.
	property bool _retired: false
	property bool _readyToSleep: false

	onSecureChanged: Qt.callLater(_checkSleep)
	onLockedChanged: Qt.callLater(_checkSleep)

	PersistentProperties {
		id: state
		reloadableId: "sessionLock"
		property bool locked: false
		property bool curtained: false
		// A copy, because WlSessionLock doesn't tell its new instance about it after a reload.
		property bool secure: false
		// Belongs to the instance that has the lock, which is the previous one until onReloaded.
		property QtObject surfaces: ownSurfaces
		onReloaded: {
			surfaces.closing()
			surfaces = ownSurfaces
			// What it showed is gone. Quickshell 0.3.2 hangs if the lock ends while it reloads.
			if (curtained) Qt.callLater(root.endCurtain)
		}
		// Fires first in a reload too, where `surfaces` still belongs to the previous instance.
		onLoaded: if (surfaces === ownSurfaces && marker.text() === "locked") {
			root._recovering = true
			auth.toysAllowed = false
			if (Compositor.isHyprland) {
				root._waiting = true
				allowRelock.running = true
			}
			root.lock()
		}
	}

	// Quickshell 0.3.2 covers the screens anew before it removes the surfaces from before a reload.
	// Sway and others end the connection of a client that covers a screen twice.
	QtObject {
		id: ownSurfaces
		signal closing()
		onClosing: root._retired = true
	}

	WlSessionLock {
		id: sessionLock
		locked: (root.locked || root.curtained) && !root._waiting
		// This also fires when the compositor refuses or ends the lock, before `locked` changes.
		onSecureChanged: {
			state.secure = secure
			Qt.callLater(root._checkRefused)
		}

		// If this failed to load, Quickshell would unlock, so all it does itself is to be black.
		WlSessionLockSurface {
			color: "black"

			Loader {
				id: content
				anchors.fill: parent
				focus: true

				Connections {
					target: ownSurfaces
					function onClosing() { content.Window.window?.close() }
				}

				sourceComponent: root.locked ? lockScreen : root._curtain
			}
		}
	}

	AuthContext {
		id: auth
		onUnlocked: if (root.locked) {
			root._mark(false)
			state.locked = false
			root._recovering = false
			toysAllowed = true
			reset()
		}
	}

	Component {
		id: lockScreen
		LockScreen { context: auth }
	}

	function lock() {
		if (locked || _retired) return
		if (!auth.available) {
			_warn(qsTr("PAM has no “login” service in /etc/pam.d, so nothing could unlock it again."))
			return
		}
		auth.reset()
		_mark(true)
		state.locked = true
		_closePanels()
		Qt.callLater(_checkRefused)
	}

	// Covers the screens with `content`, and returns whether it does. It ends with endCurtain(), or
	// 6 seconds after the last keepCurtain(). It never affects the lock: lock() takes its place.
	function showCurtain(content: Component): bool {
		if (locked || curtained) return false
		_mark(true)
		_curtain = content
		state.curtained = true
		curtainTimeout.restart()
		Qt.callLater(_checkRefused)
		return true
	}

	function keepCurtain() {
		if (curtained) curtainTimeout.restart()
	}

	function endCurtain() {
		if (!curtained) return
		if (!locked) _mark(false)
		state.curtained = false
		_curtain = null
	}

	// Outlives the shell, so that its next run knows to lock again. The compositor keeps the session
	// locked in the meantime, with nothing on the screen to unlock it.
	function _mark(locked: bool) {
		marker.setText(locked ? "locked" : "")
	}

	function _checkRefused() {
		if (_waiting || _retired || sessionLock.locked || !(locked || curtained)) return
		// While recovering, the session is still locked, so the next run has to try again.
		if (!_recovering) _mark(false)
		endCurtain()
		state.locked = false
		_warn(qsTr("The compositor refused. Another screen locker may be running."))
	}

	// Ready once the screens are covered, or if they can't be.
	function _checkSleep() {
		_readyToSleep = logind.sleeping && (secure || !locked)
	}

	function _warn(reason: string) {
		console.warn(`Couldn't lock the session: ${reason}`)
		DueAlerts.notify(qsTr("Couldn't lock the screen"), reason)
	}

	// What takes the keyboard when it opens. A shortcut or IPC call can still open these while the
	// session is locked, and they would be there after unlocking.
	readonly property bool _panelOpen: Shortcuts.launcherVisible || Config._.wLogout.visible
		|| Config._.workspacesOverview.visible || Config._.infoOsd.visible
	on_PanelOpenChanged: if (locked && _panelOpen) Qt.callLater(_closePanels)

	function _closePanels() {
		Shortcuts.launcherVisible = false
		Config._.wLogout.visible = false
		Config._.workspacesOverview.visible = false
		Config._.infoOsd.visible = false
	}

	Timer {
		id: curtainTimeout
		interval: 6000
		onTriggered: root.endCurtain()
	}

	FileView {
		id: marker
		path: `${Quickshell.env("XDG_RUNTIME_DIR")}/quickshell-lock-${(Quickshell.env("WAYLAND_DISPLAY") ?? "").split("/").pop()}`
		blockLoading: true
		blockWrites: true
		printErrors: false
	}

	// By default Hyprland doesn't let anything lock a session again whose screen locker died. The
	// first command is for its Lua configuration, the second for the older format.
	Process {
		id: allowRelock
		command: ["sh", "-c", "hyprctl eval 'hl.config({ misc = { allow_session_lock_restore = true } })'; "
			+ "hyprctl keyword misc:allow_session_lock_restore true"]
		onExited: {
			root._waiting = false
			Qt.callLater(root._checkRefused)
		}
	}

	LogindSession {
		id: logind
		delaySleep: Config._.lock.beforeSleep && !root._readyToSleep && !root._retired
		onLockRequested: root.lock()
		onSleepingChanged: {
			if (sleeping && Config._.lock.beforeSleep) root.lock()
			Qt.callLater(root._checkSleep)
		}
	}
}
