import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.component
import qs.widget
import qs.io
import qs

Variants {
	id: root
	property color backgroundColor: "#e60c0c0c"
	property color buttonColor: "#1e1e1e"
	property color buttonHoverColor: "#3700b3"
	default property list<WLogoutButton> buttons

	function dismiss() { Config._.wLogout.visible = false }
	function run(button: WLogoutButton) {
		dismiss()
		button.exec()
	}

	model: Quickshell.screens
	PanelWindow {
		id: window
		property var modelData
		screen: modelData
		// TODO: `Config._.wLogout.visible` should not control all subclasses of wlogout
		visible: !Config.services.compositor.isOverlaid && Config._.wLogout.visible
		exclusionMode: ExclusionMode.Ignore
		focusable: true
		Component.onCompleted: if (window.WlrLayershell) {
			window.WlrLayershell.layer = WlrLayer.Overlay
			window.WlrLayershell.keyboardFocus = WlrKeyboardFocus.Exclusive
		}
		color: "transparent"

		contentItem {
			focus: true
			Keys.onPressed: event => {
				// A key still held from opening the menu must not choose an action.
				if (event.isAutoRepeat) return
				if (event.key == Qt.Key_Escape) root.dismiss()
				else {
					const button = buttons.find(button => event.key == button.keybind)
					if (button) root.run(button)
				}
			}
		}

		anchors {
			top: true
			left: true
			bottom: true
			right: true
		}

		Rectangle {
			color: Config._.style.wLogout.bg
			anchors.fill: parent

			MouseArea {
				anchors.fill: parent
				onClicked: root.dismiss()

				GridLayout {
					anchors.centerIn: parent

					width: parent.width * 0.75
					height: parent.height * 0.75

					columns: 3
					columnSpacing: 0
					rowSpacing: 0

					Repeater {
						model: buttons
						delegate: Rectangle {
							required property WLogoutButton modelData
							Layout.fillWidth: true
							Layout.fillHeight: true

							color: ma.containsMouse ? Config._.style.wLogout.buttonHoverBg : Config._.style.wLogout.buttonBg
							border.color: "black"
							border.width: ma.containsMouse ? 0 : 1

							MouseArea {
								id: ma
								anchors.fill: parent
								hoverEnabled: true
								onClicked: root.run(modelData)
							}

							Image {
								id: icon
								anchors.centerIn: parent
								source: Config.iconUrl("wlogout/" + modelData.icon + ".png")
								width: parent.width * 0.25; height: parent.width * 0.25
								cache: false
							}

							Text {
								anchors {
									top: icon.bottom
									topMargin: 20
									horizontalCenter: parent.horizontalCenter
								}

								uiText: modelData.text
								font.pointSize: 20
								color: "white"
							}
						}
					}
				}
			}
		}
	}
}
