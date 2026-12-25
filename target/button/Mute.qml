import qs
import qs.target

ButtonTarget {
	label: Config.services.audio.muted ? qsTr("Unmute") : qsTr("Mute")
	enabled: !!Config.services.audio.name

	function trigger() { Config.services.audio.toggleMute() }
}
