import qs
import qs.target

ValueTarget {
	label: qsTr("Volume")
	value: Config.services.audio.volume
	stepSize: 0.05
	text: qsTr("%1%").arg(Math.round(value * 100))
	enabled: !!Config.services.audio.name

	function set(value: real) { Config.services.audio.setVolume(value) }
}
