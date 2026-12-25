import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs

// Checks passwords with PAM, and holds what the lock screens on all monitors share. PAM runs in a
// process that Quickshell forks, so a slow check doesn't block the shell.
//
// `unlocked` is the only way out. It fires when PAM accepts, or when a toy is won and the
// configuration lets that unlock.
Scope {
	id: root

	// What is typed so far, in the password field or past a toy.
	property string entry: ""
	// The password field is up, instead of the toy.
	property bool passwordShown: false
	// Off after a crash, because the toy may have caused it.
	property bool toysAllowed: true

	readonly property bool checking: pam.active && !asking
	// PAM wants something besides the password, such as a one-time code. `prompt` says what.
	property bool asking: false
	property bool answerVisible: false
	property string prompt: ""
	// The check is taking so long that the user may give up on it.
	property bool slow: false

	// What to tell the user about the last thing that happened, and whether it went wrong.
	property string message: ""
	property bool failed: false
	// Wrong passwords since the screen was locked.
	property int failures: 0

	// The configured service if it exists, so that a wrong name can't lock the user out.
	readonly property string service: configuredService.text() ? Config._.lock.pamService : "login"
	readonly property bool available: !!(configuredService.text() || loginService.text())

	// Only held until PAM asks for it, which is right after it starts.
	property string _password: ""
	// Enter was pressed during a check, so `entry` is next if this one fails.
	property bool _queued: false
	property var _said: []

	signal unlocked()

	function reset() {
		cancel()
		entry = ""
		passwordShown = false
		failures = 0
	}

	function submit() {
		if (asking) {
			const answer = entry
			entry = ""
			asking = false
			pam.respond(answer)
		} else if (pam.active) {
			_queued = entry !== ""
		} else if (entry) {
			_password = entry
			entry = ""
			_said = []
			_say("", false)
			// It reports most failures through onCompleted, but not a missing service.
			if (!pam.start() && _password) _finish(PamResult.Error)
		}
	}

	// Stops the check. PAM can't accept anything after this.
	function cancel() {
		pam.abort()
		_password = ""
		_queued = false
		asking = false
		_say("", false)
	}

	function showPassword() {
		entry = ""
		passwordShown = true
	}

	function showToy() {
		entry = ""
		passwordShown = false
	}

	function win() {
		if (passwordShown) return
		if (Config._.lock.win === "unlock") {
			unlocked()
			return
		}
		showPassword()
		_say(qsTr("You won. Now type your password."), false)
	}

	function lose() {
		if (!passwordShown) _say(qsTr("You lost."), false)
	}

	function _say(text: string, failed: bool) {
		message = text
		root.failed = failed
	}

	function _finish(result: int) {
		const queued = _queued
		_password = ""
		_queued = false
		asking = false
		if (result === PamResult.Success) {
			unlocked()
			return
		}
		if (result !== PamResult.Error) failures += 1
		// PAM explains a lockout itself. The password may have been right then.
		const reason = result === PamResult.Failed ? (_said.length ? [] : [qsTr("Wrong password.")])
			: result === PamResult.MaxTries ? [qsTr("Too many wrong passwords. Wait before you try again.")]
			: [qsTr("Couldn't check the password.")]
		_say(reason.concat(_said).join("\n"), true)
		if (queued) submit()
	}

	onCheckingChanged: slow = false
	onEntryChanged: {
		_queued = false
		if (entry) forget.restart()
	}

	// A password that was typed and left there.
	Timer {
		id: forget
		interval: 60000
		onTriggered: root.entry = ""
	}

	Timer {
		interval: 10000
		running: root.checking
		onTriggered: root.slow = true
	}

	FileView {
		id: configuredService
		path: "/etc/pam.d/" + Config._.lock.pamService
		blockLoading: true
		printErrors: false
	}

	FileView {
		id: loginService
		path: "/etc/pam.d/login"
		blockLoading: true
		printErrors: false
	}

	PamContext {
		id: pam
		config: root.service
		onPamMessage: {
			if (!responseRequired) {
				if (message.trim()) root._said = root._said.concat([message.trim()])
			} else if (root._password && !responseVisible) {
				const password = root._password
				root._password = ""
				respond(password)
			} else {
				root.prompt = message.trim()
				root.answerVisible = responseVisible
				root.asking = true
			}
		}
		onCompleted: result => root._finish(result)
	}
}
