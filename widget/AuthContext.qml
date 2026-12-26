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

	// The first service that exists, so that a wrong name can't lock the user out.
	//
	// PAM looks for the files that a service includes only next to it, not in both directories. So
	// where a distribution keeps "login" in /usr/lib/pam.d, this uses the file that its password
	// check is in, which includes nothing: "common-auth" on openSUSE, "base-auth" on Alpine. The
	// administrator's version of it in /etc/pam.d comes first, as it does for "login" itself.
	readonly property list<PamService> _services: [
		PamService { name: Config._.lock.pamService },
		PamService { name: "login" },
		PamService { name: "common-auth" },
		PamService { name: "base-auth" },
		PamService { name: "common-auth"; directory: "/usr/lib/pam.d" },
		PamService { name: "base-auth"; directory: "/usr/lib/pam.d" }
	]
	readonly property PamService _service: _services.find(service => service.text()) ?? null
	// PAM from Nix checks passwords with a program that only NixOS has. Elsewhere it rejects the right
	// one too. The services of NixOS name their modules by path in the Nix store, and others don't.
	readonly property bool _foreignPam: /\/nix\/store\/\S*\/libpam\.so/.test(libraries.text())
		&& !_services.some(service => service.text().includes("/nix/store/"))

	// Why no password would be accepted, or "" if PAM can check them.
	readonly property string unavailable: !_service ? qsTr("PAM has no “login” service, so nothing could unlock it again.")
		: _foreignPam ? qsTr("Quickshell from Nix can't check passwords outside NixOS, so nothing could unlock it again.")
		: ""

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
		id: libraries
		path: "/proc/self/maps"
		blockLoading: true
		printErrors: false
	}

	component PamService: FileView {
		required property string name
		property string directory: "/etc/pam.d"
		path: `${directory}/${name}`
		blockLoading: true
		printErrors: false
	}

	PamContext {
		id: pam
		configDirectory: root._service?.directory ?? "/etc/pam.d"
		config: root._service?.name ?? "login"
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
