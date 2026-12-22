import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell.Io
import qs.component
import qs

Item {
	id: root
	visible: false
	property var device: null
	property var event: ({ type: "waiting" })
	property bool hasResponse: false
	readonly property bool running: agent.running
	signal failed(string message)

	function start(device) {
		if (running)
			return
		root.device = device
		root.event = { type: "waiting" }
		root.hasResponse = false
		agent.running = true
	}

	function cancel() {
		if (running)
			agent.write(JSON.stringify({ cancel: true }) + "\n")
	}

	Process {
		id: agent
		command: ["python3", decodeURIComponent(Qt.resolvedUrl("../../io/bluetooth_pair.py").toString()
			.replace(/^file:\/\//, "")), root.device?.dbusPath ?? ""]
		stdinEnabled: true
		stdout: SplitParser {
			onRead: line => {
				const event = JSON.parse(line)
				root.hasResponse = true
				switch (event.type) {
				case "unavailable":
					// Use the system's agent, if present.
					root.device?.pair()
					break
				case "error":
					root.failed(event.message)
					break
				case "paired":
					root.device?.connect()
					break
				default:
					root.event = event
					if (!dialog.opened) dialog.open()
				}
			}
		}
		onRunningChanged: if (!running) Qt.callLater(() => {
			if (!running && root.device) {
				if (!root.hasResponse) root.device.pair()
				dialog.close()
				root.device = null
			}
		})
	}

	PanelPopup {
		id: dialog
		parent: QQC.Overlay.overlay
		anchors.centerIn: parent
		modal: true
		padding: Config._.style.panel.margins
		width: Math.min(350, parent?.width ?? 350)
		closePolicy: QQC.Popup.NoAutoClose

		contentItem: ColumnLayout {
			spacing: Config._.style.widget.margins

			Text { text: qsTr("Pair Bluetooth device"); font.bold: true }

			Text {
				Layout.fillWidth: true
				text: root.device?.name ?? ""
				textFormat: Text.PlainText
				elide: Text.ElideRight
				font.bold: true
			}
			Text {
				Layout.fillWidth: true
				wrapMode: Text.Wrap
				text: {
					switch (root.event.type) {
					case "pin": return qsTr("Enter the device PIN.")
					case "passkey": return qsTr("Enter the device passkey.")
					case "confirm": return qsTr("Does the other device also show %1?").arg(root.event.code)
					case "display": return qsTr("Type %1 on the other device and press Enter.").arg(root.event.code)
					case "authorize": return qsTr("Allow this pairing request?")
					default: return qsTr("Waiting for the device…")
					}
				}
			}
			LauncherField {
				id: code
				readonly property bool numeric: root.event.type === "passkey"
				Layout.fillWidth: true
				visible: numeric || root.event.type === "pin"
				maximumLength: numeric ? 6 : 16
				inputMethodHints: (numeric ? Qt.ImhDigitsOnly : Qt.ImhNone) | Qt.ImhSensitiveData
				onVisibleChanged: {
					clear()
					if (visible) forceActiveFocus()
				}
				onAccepted: if (confirm.enabled) confirm.clicked()
			}
			RowLayout {
				Layout.alignment: Qt.AlignRight
				PanelButton { text: qsTr("Cancel"); onClicked: root.cancel() }
				PanelButton {
					id: confirm
					visible: code.visible || ["confirm", "authorize"].includes(root.event.type)
					enabled: !code.visible || (code.numeric ? /^[0-9]{1,6}$/.test(code.text) : code.text.length > 0)
					text: qsTr("Confirm")
					onClicked: {
						agent.write(JSON.stringify({ accept: true, value: code.text }) + "\n")
						root.event = { type: "waiting" }
					}
				}
			}
		}
	}
}
