import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.io
import qs.widget

// The page for trying controls, in a normal window. Controls.showPage() opens it.
LazyLoader {
	id: root
	active: Controls.pageOpen

	FloatingWindow {
		id: window
		title: qsTr("Try controls")
		implicitWidth: 920
		implicitHeight: 680
		minimumSize: Qt.size(320, 280)
		color: page.theme.background
		// By default this goes by the color the window starts with.
		surfaceFormat.opaque: false

		function close() { Qt.callLater(() => Controls.pageOpen = false) }

		onVisibleChanged: if (!visible) close()

		Connections {
			target: Controls
			function onPageRequested() {
				ToplevelManager.toplevels.values.find(toplevel => toplevel.title === window.title)?.activate()
			}
		}

		ControlsPage {
			id: page
			anchors.fill: parent
			onCloseRequested: window.close()
		}
	}
}
