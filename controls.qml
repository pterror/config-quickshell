import QtQuick
import Quickshell
import qs
import qs.widget

// The page for trying controls, without the rest of the shell:
//   qs -p ~/.config/quickshell/controls.qml
ShellRoot {
	Component.onCompleted: Config.baseUrl = Qt.resolvedUrl(".")

	FloatingWindow {
		title: qsTr("Try controls")
		implicitWidth: 920
		implicitHeight: 680
		color: page.theme.background

		ControlsPage {
			id: page
			anchors.fill: parent
			onCloseRequested: Qt.quit()
		}
	}
}
