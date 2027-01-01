import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import qs.component
import qs
import qs.io

Item {
	id: root
	property bool active: visible

	NetworkProfiles { id: profiles; active: root.active }

	ColumnLayout {
		anchors.fill: parent

		Text { uiText: qsTr("Saved connections"); color: Config._.style.panel.fg; font.bold: true }

		QQC.ScrollView {
			Layout.fillWidth: true
			Layout.fillHeight: true
			contentWidth: availableWidth
			clip: true
			QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: Config._.style.primaryFg }

			ColumnLayout {
				width: parent.width
				spacing: 4

				Repeater {
					model: profiles.profiles
					delegate: RowLayout {
						required property var modelData
						Layout.fillWidth: true

						Text {
							Layout.fillWidth: true
							color: Config._.style.widget.fg
							textFormat: Text.PlainText
							text: modelData.name
							elide: Text.ElideRight
						}
						Text {
							color: Config._.style.widget.fg
							uiText: modelData.type === "wifi" ? qsTr("Wi-Fi")
								: modelData.type === "ethernet" ? qsTr("Ethernet")
								: modelData.type === "wireguard" ? qsTr("WireGuard") : qsTr("VPN")
						}
						PanelButton {
							text: modelData.active ? qsTr("Disconnect") : qsTr("Connect")
							enabled: !profiles.busy
							onClicked: profiles.change(["connection", modelData.active ? "down" : "up", "uuid", modelData.id])
						}
						PanelButton {
							id: actionsButton
							text: "⋯"
							Accessible.name: qsTr("Profile settings")
							onClicked: actions.open()

							property PanelPopup actions: PanelPopup {
								id: menu
								parent: actionsButton
								y: parent.height
								x: parent.width - width
								padding: Config._.style.widget.margins
								// Moves it up where it would leave the panel.
								margins: Config._.style.widget.margins

								contentItem: ColumnLayout {
									PanelButton {
										Layout.fillWidth: true
										text: qsTr("Edit…")
										onClicked: {
											menu.close()
											const editor = DesktopEntries.byId("nm-connection-editor")
											if (editor) Quickshell.execDetached(["nm-connection-editor", "--edit", modelData.id])
											else profiles.error = qsTr("Install nm-connection-editor to edit profiles.")
										}
									}
									PanelButton {
										Layout.fillWidth: true
										text: qsTr("Forget…")
										enabled: !profiles.busy
										onClicked: {
											menu.close()
											const uuid = modelData.id
											forget.prompt = Config.speak(qsTr("Forget %1?")).arg(modelData.name)
											forget.action = () => profiles.change(["connection", "delete", "uuid", uuid])
											forget.open()
										}
									}
								}
							}
						}
					}
				}
				Text {
					Layout.fillWidth: true
					visible: profiles.profiles.length === 0
					uiText: qsTr("No saved connections")
					color: Config._.style.widget.fg
				}
			}
		}

		Text {
			Layout.fillWidth: true
			visible: text !== ""
			text: profiles.error
			textFormat: Text.PlainText
			wrapMode: Text.Wrap
			color: Config._.style.widget.fg
		}

		RowLayout {
			Layout.fillWidth: true
			Item { Layout.fillWidth: true }
			PanelButton {
				text: qsTr("New connection…")
				onClicked: {
					const editor = DesktopEntries.byId("nm-connection-editor")
					if (editor) Quickshell.execDetached(["nm-connection-editor", "--create"])
					else profiles.error = qsTr("Install nm-connection-editor to create advanced profiles.")
				}
			}
		}
	}

	ConfirmAction { id: forget }
}
