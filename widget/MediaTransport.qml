import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.component
import qs

RowLayout {
	id: root
	required property MprisPlayer player
	property int buttonSize: Config._.style.iconButton.size
	property int iconSize: buttonSize
	spacing: Config._.style.mediaPlayer.controlGap

	HoverIcon {
		size: root.buttonSize
		maxSize: root.iconSize
		Layout.preferredWidth: size
		Layout.preferredHeight: size
		enabled: root.player?.canGoPrevious ?? false
		opacity: enabled ? 1 : 0.45
		source: Config.iconUrl("flat/media_previous.svg")
		Accessible.name: qsTr("Previous track")
		onClicked: root.player.previous()
	}

	HoverIcon {
		readonly property bool playing: root.player?.isPlaying ?? false
		size: root.buttonSize
		maxSize: root.iconSize
		Layout.preferredWidth: size
		Layout.preferredHeight: size
		enabled: (playing ? root.player?.canPause : root.player?.canPlay) ?? false
		opacity: enabled ? 1 : 0.45
		source: Config.iconUrl(playing ? "flat/media_pause.svg" : "flat/media_play.svg")
		Accessible.name: playing ? qsTr("Pause") : qsTr("Play")
		onClicked: {
			if (playing) root.player.pause()
			else root.player.play()
		}
	}

	HoverIcon {
		size: root.buttonSize
		maxSize: root.iconSize
		Layout.preferredWidth: size
		Layout.preferredHeight: size
		enabled: root.player?.canGoNext ?? false
		opacity: enabled ? 1 : 0.45
		source: Config.iconUrl("flat/media_next.svg")
		Accessible.name: qsTr("Next track")
		onClicked: root.player.next()
	}
}
