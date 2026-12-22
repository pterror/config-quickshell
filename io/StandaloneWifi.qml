pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
	id: root
	property var adapters: []
	property string selectedInterface: ""
	readonly property var connectedAdapter: adapters.find(item => item.connected) ?? null
	readonly property var adapter: adapters.find(item => item.interface === selectedInterface)
		?? connectedAdapter ?? adapters[0] ?? null
	readonly property string interfaceName: adapter?.interface ?? ""
	readonly property bool connected: !!connectedAdapter
	readonly property string currentName: connectedAdapter?.ssid ?? ""
	readonly property int strength: connectedAdapter?.strength ?? 0
	property string error: ""
	property string notice: ""
	property string pythonPath: ""
	property string diagnostic: ""
	signal hotspotCreated(string password)
	property bool active: false
	property var request: null
	property bool sendingAction: false
	readonly property bool busy: request !== null

	function run(action, options = {}) {
		if (busy)
			return
		error = ""
		notice = ""
		if (!pythonPath) {
			error = qsTr("Install python3 for this Wi-Fi operation.")
			return
		}
		request = Object.assign({ action, interface: interfaceName }, options)
		if (!process.running) startAction()
	}

	function startAction() {
		sendingAction = true
		process.running = true
	}

	Process {
		running: true
		command: ["sh", "-c", "command -v python3"]
		stdout: StdioCollector { id: pythonOutput }
		onExited: code => {
			if (code === 0) root.pythonPath = pythonOutput.text.trim()
			else root.diagnostic = qsTr("Install python3 to manage standalone Wi-Fi.")
		}
	}

	Timer {
		interval: root.active ? 2200 : 15000
		running: !!root.pythonPath && Networking.backend !== NetworkBackendType.NetworkManager
		repeat: true
		triggeredOnStart: true
		onTriggered: if (!root.busy) process.running = true
	}

	Process {
		id: process
		command: [root.pythonPath, decodeURIComponent(Qt.resolvedUrl("standalone_wifi.py").toString().replace(/^file:\/\//, ""))]
		stdinEnabled: true
		onStarted: {
			write(JSON.stringify(root.sendingAction ? root.request : { action: "status" }) + "\n")
			if (root.sendingAction && root.request?.password)
				root.request = { action: root.request.action }
		}
		stdout: StdioCollector { id: output }
		onExited: exitCode => {
			try {
				const result = JSON.parse(output.text)
				if ((!root.sendingAction || !result.error) && JSON.stringify(root.adapters) !== JSON.stringify(result.adapters))
					root.adapters = result.adapters
				root.diagnostic = result.diagnostic ?? ""
				if (root.sendingAction) {
					root.error = result.error ?? ""
					root.notice = result.notice ?? ""
					if (result.credential) root.hotspotCreated(result.credential)
				}
			} catch (error) {
				if (root.sendingAction)
					root.error = qsTr("The standalone Wi-Fi helper could not run.")
			}
			if (root.sendingAction) {
				root.sendingAction = false
				root.request = null
			} else if (root.request) {
				Qt.callLater(root.startAction)
			}
		}

		onRunningChanged: if (!running) Qt.callLater(() => {
			if (!running && root.sendingAction) {
				root.error = qsTr("The standalone Wi-Fi helper could not start. Check that python3 is installed.")
				root.sendingAction = false
				root.request = null
			}
		})
	}
}
