//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.component
import qs.io
import qs.widget
import qs.widget.connectivity
import qs.window

ShellRoot {
	Component.onCompleted: Config.baseUrl = Qt.resolvedUrl(".")

	SettingsWindow {}
	ControlsWindow {}

	FloatingWindow {
		id: window
		title: qsTr("Quickshell")
		implicitWidth: 640
		implicitHeight: 560
		color: Config._.style.panel.bg

		ColumnLayout {
			anchors.fill: parent
			anchors.margins: Config._.style.panel.margins

			TrayStatus {
				Layout.alignment: Qt.AlignRight
				Layout.preferredHeight: Config._.style.hBar.height
				anchorWindow: window
				anchorItem: window.contentItem
			}

			TabbedView {
				Layout.fillWidth: true
				Layout.fillHeight: true
				tabs: [
					{ label: qsTr("Search"), component: search },
					{ label: qsTr("Network"), component: network },
					{ label: qsTr("Bluetooth"), component: bluetooth },
					{ label: qsTr("Audio"), component: audio },
				]
			}
		}

		Component { id: search; LauncherContent { focusOnOpen: true } }
		Component { id: network; NetworkPanel {} }
		Component { id: bluetooth; BluetoothPanel {} }
		Component {
			id: audio
			ColumnLayout {
				VolumeControls {
					Layout.alignment: Qt.AlignHCenter
					Layout.preferredWidth: implicitWidth
					Layout.preferredHeight: implicitHeight
				}
				MediaControls { Layout.alignment: Qt.AlignHCenter }
			}
		}
	}
}
