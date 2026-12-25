import qs
import qs.target

TextTarget {
	label: qsTr("Your name")
	text: Config._.name

	function set(text: string) { Config.set("name", text) }
}
