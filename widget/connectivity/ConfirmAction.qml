import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.component
import qs

PanelPopup {
	id: root

	property string prompt
	property var action

	parent: QQC.Overlay.overlay
	anchors.centerIn: parent
	modal: true
	padding: Config._.style.panel.margins
	width: Math.min(330, parent?.width ?? 330)

	contentItem: ColumnLayout {
		spacing: Config._.style.widget.margins

		Text {
			Layout.fillWidth: true
			text: root.prompt
			textFormat: Text.PlainText
			wrapMode: Text.Wrap
		}

		RowLayout {
			Layout.alignment: Qt.AlignRight

			PanelButton { text: qsTr("Cancel"); onClicked: root.close() }

			PanelButton {
				text: qsTr("Forget")
				onClicked: {
					if (root.action) root.action()
					root.close()
				}
			}
		}
	}

	onClosed: action = null
}
