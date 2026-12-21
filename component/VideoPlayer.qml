import QtQuick
import QtMultimedia

VideoOutput {
	id: root
	property alias source: mediaPlayer.source
	property alias loops: mediaPlayer.loops
	property alias autoPlay: mediaPlayer.autoPlay
	property alias muted: audio.muted
	property alias playbackState: mediaPlayer.playbackState
	property alias playing: mediaPlayer.playing
	anchors.fill: parent
	fillMode: VideoOutput.PreserveAspectCrop
	signal errorOccurred(var error, string errorString)

	function play() { mediaPlayer.play() }
	function pause() { mediaPlayer.pause() }

	MediaPlayer {
		id: mediaPlayer
		videoOutput: root
		audioOutput: AudioOutput { id: audio }
		loops: MediaPlayer.Infinite
		autoPlay: true
		onErrorOccurred: (error, errorString) => root.errorOccurred(error, errorString)
	}
}
