import QtQuick
import Quickshell.Io

Item {
	id: root
	property bool active: false
	property var profiles: []
	property string error: ""
	readonly property bool busy: action.running

	function change(args) {
		if (action.running)
			return
		error = ""
		action.command = ["nmcli", "--wait", "35"].concat(args)
		action.running = true
	}

	function fields(line) {
		const result = [""]
		let escaped = false
		for (const character of line) {
			if (escaped) {
				result[result.length - 1] += character
				escaped = false
			} else if (character === "\\") {
				escaped = true
			} else if (character === ":") {
				result.push("")
			} else {
				result[result.length - 1] += character
			}
		}
		return result
	}

	Timer {
		interval: 2500
		running: root.active
		repeat: true
		triggeredOnStart: true
		onTriggered: list.running = true
	}

	Process {
		id: list
		command: ["nmcli", "--terse", "--escape", "yes", "--fields", "UUID,TYPE,ACTIVE,NAME", "connection", "show"]
		environment: ({ LC_ALL: "C" })
		stdout: StdioCollector { id: output }
		onExited: code => {
			root.profiles = code === 0
				? output.text.replace(/\n$/, "").split("\n").map(root.fields)
					.filter(row => ["vpn", "wireguard", "802-11-wireless", "802-3-ethernet", "wifi", "ethernet"].includes(row[1]))
					.map(row => ({ id: row[0], type: row[1].replace("802-11-wireless", "wifi").replace("802-3-ethernet", "ethernet"), active: row[2] === "yes", name: row[3] }))
				: []
		}
	}

	Process {
		id: action
		stderr: StdioCollector { id: errors }
		onExited: code => {
			if (code !== 0)
				root.error = errors.text.trim() || qsTr("NetworkManager could not apply the change.")
			list.running = true
		}
	}
}
