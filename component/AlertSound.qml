import QtQuick
import QtMultimedia
import qs

// Plays the alert sound once, as soon as it is created.
MediaPlayer {
	id: root
	signal finished()

	source: Config.soundUrl("report_body.mp3")
	audioOutput: AudioOutput {}
	Component.onCompleted: play()
	onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) finished()
	onErrorOccurred: (error, message) => {
		console.warn(`Alert sound failed: ${message}`)
		finished()
	}
}
