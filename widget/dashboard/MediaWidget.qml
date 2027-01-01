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
	preferredContentHeight: Math.max(126, content.implicitHeight + 2 * contentMargins)
	readonly property var player: Config.mpris.currentPlayer

	ColumnLayout {
		id: content
		anchors.fill: parent
		spacing: 4

		WidgetText {
			widget: root
			widgetPart: "title"
			defaultColor: Config._.style.panel.fg
			Layout.fillWidth: true
			text: root.player?.trackTitle || Config.speak(qsTr("No media playing"))
			font.bold: true
			textFormat: Text.PlainText
			elide: Text.ElideRight
		}

		WidgetText {
			widget: root
			widgetPart: "artist"
			defaultColor: Config._.style.panel.fg
			Layout.fillWidth: true
			visible: !!text
			text: root.player?.trackArtist ?? ""
			textFormat: Text.PlainText
			elide: Text.ElideRight
		}

		MediaTransport {
			Layout.alignment: Qt.AlignHCenter
			player: root.player
		}
	}
}
