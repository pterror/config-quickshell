import qs
import qs.target

ValueTarget {
	label: qsTr("Microphone volume")
	value: Config.services.audio.micVolume
	stepSize: 0.05
	text: qsTr("%1%").arg(Math.round(value * 100))
	enabled: !!Config.services.audio.micName

	function set(value: real) { Config.services.audio.setMicVolume(value) }
}
