import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell.Io
import qs.component
import qs

PanelPopup {
	id: root

	property string interfaceName: ""
	property string summary: ""
	property bool managed: false

	parent: QQC.Overlay.overlay
	anchors.centerIn: parent
	width: Math.min(390, parent?.width ?? 390)
	padding: Config._.style.panel.margins
	modal: true

	onOpened: if (managed && interfaceName) details.running = true
	onClosed: details.running = false

	Process {
		id: details
		command: ["nmcli", "--mode", "multiline", "--fields",
			"GENERAL.DEVICE,GENERAL.CONNECTION,GENERAL.HWADDR,IP4,IP6", "device", "show", root.interfaceName]
		stdout: StdioCollector { id: output }
		stderr: StdioCollector { id: errors }
	}

	contentItem: ColumnLayout {
		spacing: Config._.style.widget.margins

		Text { uiText: qsTr("Connection details"); font.bold: true }

		QQC.ScrollView {
			Layout.fillWidth: true
			Layout.preferredHeight: 235
			contentWidth: availableWidth
			clip: true
			QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: Config._.style.primaryFg }

			QQC.TextArea {
				readOnly: true
				selectByMouse: true
				color: Config._.style.widget.fg
				font.family: Config._.font.family
				font.pointSize: Config._.style.widget.fontSize
				background: null
				textFormat: TextEdit.PlainText
				wrapMode: TextEdit.Wrap
				text: !root.managed ? root.summary : details.running ? Config.speak(qsTr("Loading…"))
					: output.text.trim() || errors.text.trim() || Config.speak(qsTr("Connection details are unavailable."))
			}
		}

		PanelButton {
			Layout.alignment: Qt.AlignRight
			text: qsTr("Close")
			onClicked: root.close()
		}
	}
}
