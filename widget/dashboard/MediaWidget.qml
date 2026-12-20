import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.component
import qs

DashboardWidget {
	id: root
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
			color: Config._.style.panel.fg
			font.bold: true
			elide: Text.ElideRight
		}

		Text {
			Layout.fillWidth: true
			visible: !!text
			text: root.player?.trackArtist ?? ""
			color: Config._.style.panel.fg
			elide: Text.ElideRight
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter

			QQC.Button {
				text: qsTr("Previous")
				enabled: root.player?.canGoPrevious ?? false
				onClicked: root.player?.previous()
			}

			QQC.Button {
				readonly property bool playing: root.player?.playbackState === MprisPlaybackState.Playing
				text: playing ? qsTr("Pause") : qsTr("Play")
				enabled: (playing ? root.player?.canPause : root.player?.canPlay) ?? false
				onClicked: {
					if (playing) root.player?.pause()
					else root.player?.play()
				}
			}

			QQC.Button {
				text: qsTr("Next")
				enabled: root.player?.canGoNext ?? false
				onClicked: root.player?.next()
			}
		}
	}
}
