import QtQuick
import Quickshell
import Quickshell.Io

// Listens to logind for `loginctl lock-session` and for the machine going to sleep. Without logind
// this does nothing.
//
// There is no signal for Unlock on purpose: logind sends it for any process of the same user,
// without asking for a password.
Scope {
	id: root

	// While this is set, sleep waits up to 5 seconds, logind's default limit.
	property bool delaySleep: false
	// Between the announcement of sleep and waking up.
	property bool sleeping: false

	property string _path: ""

	signal lockRequested()

	Process {
		running: true
		// "auto" is the user's graphical session if the shell runs outside of one, as a user service does.
		command: ["busctl", "--system", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
			"org.freedesktop.login1.Manager", "GetSession", "s", "auto"]
		stdout: StdioCollector {
			onStreamFinished: {
				root._path = /^o "(\/[\w\/]+)"/.exec(text)?.[1] ?? ""
				if (root._path) monitor.running = true
			}
		}
	}

	Process {
		id: monitor
		property string signalName: ""
		command: ["dbus-monitor", "--system",
			`type='signal',sender='org.freedesktop.login1',path='${root._path}',interface='org.freedesktop.login1.Session',member='Lock'`,
			"type='signal',sender='org.freedesktop.login1',path='/org/freedesktop/login1',interface='org.freedesktop.login1.Manager',member='PrepareForSleep'"]
		stdout: SplitParser {
			onRead: line => {
				if (line.startsWith("signal ")) {
					monitor.signalName = /; member=(\w+)$/.exec(line)?.[1] ?? ""
					if (monitor.signalName === "Lock") root.lockRequested()
				} else if (monitor.signalName === "PrepareForSleep") {
					root.sleeping = line.trim() === "boolean true"
				}
			}
		}
		onExited: retry.start()
	}

	Timer {
		id: retry
		interval: 5000
		onTriggered: monitor.running = true
	}

	// Sleep waits for as long as this process runs. It ends by itself if the shell dies.
	Process {
		running: root.delaySleep
		stdinEnabled: true
		command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell",
			"--why=Lock the screen first", "cat"]
	}
}
