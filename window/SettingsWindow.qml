import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.io
import qs.widget.settings

// Settings of the whole shell, in a normal window. SettingsControl opens it.
LazyLoader {
	id: root
	active: SettingsControl.open

	FloatingWindow {
		id: window
		title: qsTr("Shell settings")
		implicitWidth: 860
		implicitHeight: 680
		minimumSize: Qt.size(320, 280)
		color: view.theme.background
		// By default this goes by the color the window starts with.
		surfaceFormat.opaque: false

		function close() { Qt.callLater(() => SettingsControl.open = false) }

		// Wayland only lets a compositor raise windows, so this asks it to. Without the
		// foreign-toplevel protocol the window is shown afresh, which puts it in front.
		function bringForward() {
			const toplevel = ToplevelManager.toplevels.values.find(toplevel => toplevel.title === title)
			if (toplevel) toplevel.activate()
			else {
				reopening = true
				visible = false
				visible = true
				reopening = false
			}
		}
		property bool reopening: false

		onVisibleChanged: if (!visible && !reopening) close()

		Connections {
			target: SettingsControl
			function onRequested() { window.bringForward() }
		}

		SettingsView {
			id: view
			anchors.fill: parent
			focus: true
			onCloseRequested: window.close()
		}
	}
}
