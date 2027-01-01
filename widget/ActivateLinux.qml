import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.component
import qs

Rectangle {
	anchors.right: parent.right; anchors.bottom: parent.bottom
	anchors.rightMargin: 50; anchors.bottomMargin: 50
	width: content.implicitWidth
	height: content.implicitHeight
	color: "transparent"

	ColumnLayout {
		id: content

		Text {
			Layout.alignment: Qt.AlignLeft
			color: Config._.style.activateLinux.fg
			font.pointSize: 22
			textFormat: Text.PlainText
			uiText: "Activate " + Config._.activateLinux.name
		}

		Text {
			Layout.alignment: Qt.AlignLeft
			color: Config._.style.activateLinux.fg
			font.pointSize: 14
			textFormat: Text.PlainText
			uiText: "Go to Settings to activate " + Config._.activateLinux.name
		}
	}
}
