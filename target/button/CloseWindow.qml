import qs.io
import qs.target

ButtonTarget {
	label: qsTr("Close the window")

	function trigger() { WindowIndex.currentWindow()?.close() }
}
