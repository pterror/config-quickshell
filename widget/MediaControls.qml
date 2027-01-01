import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.component
import qs

Item {
	id: root
	readonly property MprisPlayer player: Config.mpris.currentPlayer
	readonly property bool showPosition: !!player?.positionSupported && player.length > 0
	property real position: 0
	implicitWidth: 350
	implicitHeight: content.implicitHeight + Config._.style.panel.margins * 2

	function refreshPosition() {
		if (seek?.pressed) return
		position = showPosition ? Math.max(0, Math.min(player.position, player.length)) : 0
	}

	function formatTime(seconds) {
		const whole = Math.floor(seconds)
		return Math.floor(whole / 60) + ":" + String(whole % 60).padStart(2, "0")
	}

	Component.onCompleted: refreshPosition()
	onPlayerChanged: refreshPosition()
	onShowPositionChanged: refreshPosition()

	Timer {
		interval: 500
		repeat: true
		running: root.visible && root.showPosition && root.player.isPlaying
		onTriggered: root.refreshPosition()
	}

	Connections {
		target: root.player
		function onPositionChanged() { root.refreshPosition() }
		function onPostTrackChanged() { root.refreshPosition() }
		function onIsPlayingChanged() { root.refreshPosition() }
		function onLengthChanged() { root.refreshPosition() }
	}

	ColumnLayout {
		id: content
		anchors.fill: parent
		anchors.margins: Config._.style.panel.margins
		spacing: Config._.style.mediaPlayer.controlsGap

		ComboBox {
			Layout.fillWidth: true
			visible: count > 1
			model: Config.mpris.players.map(player => player.identity || player.dbusName)
			currentIndex: Config.mpris.players.indexOf(root.player)
			Accessible.name: qsTr("Media player")
			onActivated: index => Config.mpris.selectedPlayer = Config.mpris.players[index]
		}

		RowLayout {
			Layout.fillWidth: true

			Image {
				visible: status === Image.Ready
				Layout.preferredWidth: 72
				Layout.preferredHeight: 72
				sourceSize: Qt.size(144, 144)
				asynchronous: true
				fillMode: Image.PreserveAspectFit
				source: root.player?.trackArtUrl || ""
			}

			ColumnLayout {
				Layout.fillWidth: true
				spacing: 2

				Text {
					Layout.fillWidth: true
					elide: Text.ElideRight
					textFormat: Text.PlainText
					font.bold: true
					text: root.player?.trackTitle || (root.player ? root.player.identity || root.player.dbusName : Config.speak(qsTr("No media players")))
				}

				Text {
					Layout.fillWidth: true
					visible: !!text
					elide: Text.ElideRight
					textFormat: Text.PlainText
					text: [root.player?.trackArtist, root.player?.trackAlbum].filter(Boolean).join(" · ")
				}
			}
		}

		RowLayout {
			Layout.fillWidth: true
			visible: root.showPosition

			BarSlider {
				id: seek
				property MprisPlayer seekPlayer
				property real seekTrack: -1
				property bool edited: false
				Layout.fillWidth: true
				enabled: root.player?.canSeek ?? false
				to: root.player?.length || 1
				value: root.position
				reservePercentage: false
				text: qsTr("%1 / %2").arg(root.formatTime(value)).arg(root.formatTime(to))
				Accessible.name: qsTr("Playback position")
				onPressedChanged: {
					if (pressed) {
						edited = false
						seekPlayer = root.player
						seekTrack = root.player?.uniqueId ?? -1
					} else {
						if (edited && seekPlayer && seekPlayer === root.player && seekTrack === seekPlayer.uniqueId
							&& seekPlayer.canSeek) {
							seekPlayer.position = value
						}
						root.refreshPosition()
					}
				}
				onMoved: {
					if (pressed) edited = true
					else if (root.player?.canSeek) {
						root.player.position = value
						root.refreshPosition()
					}
				}
			}
		}

		MediaTransport {
			visible: !!root.player
			Layout.alignment: Qt.AlignHCenter
			player: root.player
		}

		RowLayout {
			Layout.alignment: Qt.AlignHCenter
			visible: shuffle.visible || repeat.visible || raise.visible

			PanelButton {
				id: shuffle
				visible: root.player?.shuffleSupported ?? false
				enabled: root.player?.canControl ?? false
				text: root.player?.shuffle ? qsTr("Shuffle on") : qsTr("Shuffle off")
				onClicked: root.player.shuffle = !root.player.shuffle
			}

			PanelButton {
				id: repeat
				visible: root.player?.loopSupported ?? false
				enabled: root.player?.canControl ?? false
				text: root.player?.loopState === MprisLoopState.Track ? qsTr("Repeat track")
					: root.player?.loopState === MprisLoopState.Playlist ? qsTr("Repeat all") : qsTr("Repeat off")
				onClicked: {
					const states = [MprisLoopState.None, MprisLoopState.Playlist, MprisLoopState.Track]
					root.player.loopState = states[(states.indexOf(root.player.loopState) + 1) % states.length]
				}
			}

			PanelButton {
				id: raise
				visible: root.player?.canRaise ?? false
				text: qsTr("Open player")
				onClicked: root.player.raise()
			}
		}

		RowLayout {
			Layout.fillWidth: true
			visible: root.player?.volumeSupported ?? false
			enabled: root.player?.canControl ?? false

			Text { uiText: qsTr("Player volume") }

			BarSlider {
				Layout.fillWidth: true
				value: root.player?.volume ?? 0
				text: qsTr("%1%").arg(Math.round(value * 100))
				Accessible.name: qsTr("Player volume")
				onMoved: root.player.volume = value
			}
		}
	}
}
