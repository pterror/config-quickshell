import QtQuick
import QtQuick.Layouts
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 256
	minimumContentWidth: implicitWidth
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: 126
	readonly property var player: Config.mpris.currentPlayer

	ColumnLayout {
		anchors.fill: parent
		spacing: 4

		Text {
			Layout.fillWidth: true
			text: root.player?.trackTitle || qsTr("No media playing")
			color: root.configuredColor("textColor", Config._.style.panel.fg)
			font.pointSize: root.configuredTextSize()
			font.bold: true
			elide: Text.ElideRight
		}

		Text {
			Layout.fillWidth: true
			visible: !!text
			text: root.player?.trackArtist ?? ""
			color: root.configuredColor("textColor", Config._.style.panel.fg)
			font.pointSize: root.configuredTextSize()
			elide: Text.ElideRight
		}

		MediaTransport {
			Layout.alignment: Qt.AlignHCenter
			player: root.player
		}
	}
}
