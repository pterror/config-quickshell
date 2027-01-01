import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.component
import qs

Item {
	id: root
	implicitWidth: 420
	implicitHeight: focusedDevice ? 220 : 430
	property BluetoothDevice focusedDevice: null
	property bool active: visible
	property string selectedAdapter: ""
	property string message: ""
	property var scanAdapter: null
	property var pairingDevice: null
	property string inputStatus: "checking"
	readonly property var adapters: Bluetooth.adapters.values
	readonly property var adapter: focusedDevice?.adapter
		?? adapters.find(item => item.adapterId === selectedAdapter) ?? Bluetooth.defaultAdapter
	readonly property var devices: focusedDevice ? [focusedDevice] : (adapter?.devices.values.slice() ?? [])
		.filter(device => device.paired || device.connected || device.deviceName || device.pairing)
		.sort((a, b) => Number(b.connected) - Number(a.connected) || Number(b.paired) - Number(a.paired)
			|| a.name.localeCompare(b.name))

	function stopDiscovery() {
		if (scanAdapter) scanAdapter.discovering = false
		scanAdapter = null
		scanTimer.stop()
	}

	onActiveChanged: if (!active) {
		stopDiscovery()
		pairing.cancel()
	}
	onAdapterChanged: if (scanAdapter && scanAdapter !== adapter) stopDiscovery()
	Component.onDestruction: stopDiscovery()

	BluetoothInputGuard { id: inputGuard }

	Timer {
		interval: 2500
		running: root.active && !root.focusedDevice && (root.adapter?.enabled ?? false)
		repeat: true
		triggeredOnStart: true
		onTriggered: root.inputStatus = inputGuard.status()
	}

	Timer {
		id: scanTimer
		interval: 20000
		onTriggered: root.stopDiscovery()
	}

	Connections {
		target: root.pairingDevice
		function onPairingChanged() {
			if (root.pairingDevice && !root.pairingDevice.pairing && !root.pairingDevice.paired)
				root.message = qsTr("Pairing did not complete. Check the device and try again.")
		}
		function onPairedChanged() {
			if (root.pairingDevice?.paired) {
				root.message = ""
				if (!pairing.running) root.pairingDevice.connect()
			}
		}
	}

	ColumnLayout {
		anchors.fill: parent
		anchors.margins: Config._.style.panel.margins
		spacing: Config._.style.widget.margins

		RowLayout {
			Layout.fillWidth: true
			Text { uiText: root.focusedDevice ? qsTr("Bluetooth device") : qsTr("Bluetooth"); font.bold: true }
			Switch {
				visible: !root.focusedDevice && !!root.adapter
				checkable: false
				enabled: root.adapter?.state !== BluetoothAdapterState.Blocked
					&& (!root.adapter?.enabled || root.inputStatus === "ready")
				Accessible.name: qsTr("Bluetooth")
				checked: root.adapter?.enabled ?? false
				onClicked: {
					if (!root.adapter.enabled) {
						root.adapter.enabled = true
					} else {
						root.inputStatus = inputGuard.status()
						if (root.inputStatus === "ready") {
							root.stopDiscovery()
							root.adapter.enabled = false
						}
					}
				}
			}
			Item { Layout.fillWidth: true }

			PanelButton {
				visible: !root.focusedDevice && !!root.adapter
				enabled: root.adapter?.enabled ?? false
				text: root.scanAdapter ? qsTr("Stop scanning") : qsTr("Scan")
				onClicked: {
					if (root.scanAdapter) {
						root.stopDiscovery()
					} else {
						root.scanAdapter = root.adapter
						root.adapter.discovering = true
						scanTimer.restart()
					}
				}
			}
		}

		ComboBox {
			Layout.fillWidth: true
			visible: !root.focusedDevice && root.adapters.length > 1
			model: root.adapters.map(adapter => adapter.name || adapter.adapterId)
			currentIndex: root.adapters.indexOf(root.adapter)
			Accessible.name: qsTr("Bluetooth adapter")
			onActivated: root.selectedAdapter = root.adapters[currentIndex].adapterId
		}

		Text {
			Layout.fillWidth: true
			visible: !root.focusedDevice && text !== ""
			wrapMode: Text.Wrap
			color: Config._.style.widget.fg
			uiText: !root.adapter ? qsTr("No Bluetooth adapter found")
				: root.adapter.state === BluetoothAdapterState.Blocked ? qsTr("Bluetooth is blocked")
				: !root.adapter.enabled ? qsTr("Bluetooth is off")
				: root.inputStatus === "checking" ? qsTr("Checking input devices…")
				: root.inputStatus === "unavailable" ? qsTr("Could not check input devices. Bluetooth will stay on.")
				: root.inputStatus === "keyboard+pointer" ? qsTr("Connect a non-Bluetooth keyboard and mouse or touchpad to turn off Bluetooth.")
				: root.inputStatus === "keyboard" ? qsTr("Connect a non-Bluetooth keyboard to turn off Bluetooth.")
				: root.inputStatus === "pointer" ? qsTr("Connect a non-Bluetooth mouse or touchpad to turn off Bluetooth.")
				: root.scanAdapter ? qsTr("Searching for devices…")
				: root.devices.length === 0 ? qsTr("Scan for nearby devices") : ""
		}

		QQC.ScrollView {
			Layout.fillWidth: true
			Layout.fillHeight: true
			contentWidth: availableWidth
			clip: true
			QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: Config._.style.primaryFg }

			ColumnLayout {
				width: parent.width
				spacing: 6
				Repeater {
					// Keeps the rows of the devices that stay, along with an open menu.
					model: ScriptModel { values: root.devices }
					delegate: RowLayout {
						required property var modelData
						Layout.fillWidth: true
						enabled: root.adapter?.enabled ?? false

						ColumnLayout {
							Layout.fillWidth: true
							spacing: 0
							Text {
								Layout.fillWidth: true
								color: Config._.style.widget.fg
								textFormat: Text.PlainText
								text: modelData.name || modelData.address
								elide: Text.ElideRight
							}
							Text {
								Layout.fillWidth: true
								color: Config._.style.widget.fg
								opacity: 0.65
								elide: Text.ElideRight
								text: (modelData.pairing ? Config.speak(qsTr("Pairing…"))
									: modelData.state === BluetoothDeviceState.Connecting ? Config.speak(qsTr("Connecting…"))
									: modelData.state === BluetoothDeviceState.Disconnecting ? Config.speak(qsTr("Disconnecting…"))
									: modelData.connected ? Config.speak(qsTr("Connected"))
									: modelData.blocked ? Config.speak(qsTr("Blocked"))
									: modelData.paired ? Config.speak(qsTr("Paired")) : Config.speak(qsTr("Nearby")))
									+ (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")
							}
						}

						PanelButton {
							text: modelData.pairing || (pairing.running && pairing.device === modelData) ? qsTr("Cancel") : modelData.blocked ? qsTr("Unblock")
								: modelData.connected ? qsTr("Disconnect") : modelData.paired ? qsTr("Connect") : qsTr("Pair")
							enabled: (!pairing.running || pairing.device === modelData)
								&& modelData.state !== BluetoothDeviceState.Disconnecting
								&& (modelData.state !== BluetoothDeviceState.Connecting || modelData.pairing)
							onClicked: {
								root.message = ""
								if (pairing.running && pairing.device === modelData) pairing.cancel()
								else if (modelData.pairing) modelData.cancelPair()
								else if (modelData.blocked) modelData.blocked = false
								else if (modelData.connected) modelData.disconnect()
								else if (modelData.paired) modelData.connect()
								else {
									root.pairingDevice = modelData
									pairing.start(modelData)
								}
							}
						}

						PanelButton {
							id: actionsButton
							visible: modelData.paired || modelData.connected
							text: "⋯"
							Accessible.name: qsTr("Device settings")
							onClicked: actions.open()
							property PanelPopup actions: PanelPopup {
								id: deviceMenu
								parent: actionsButton
								y: parent.height
								x: parent.width - width
								padding: Config._.style.widget.margins
								// Moves it up where it would leave the panel.
								margins: Config._.style.widget.margins

								contentItem: ColumnLayout {
									PanelButton {
										Layout.fillWidth: true
										text: modelData.trusted ? qsTr("Remove trust") : qsTr("Trust device")
										onClicked: {
											modelData.trusted = !modelData.trusted
											deviceMenu.close()
										}
									}
									PanelButton {
										Layout.fillWidth: true
										text: modelData.blocked ? qsTr("Unblock device") : qsTr("Block device")
										onClicked: {
											modelData.blocked = !modelData.blocked
											deviceMenu.close()
										}
									}
									PanelButton {
										Layout.fillWidth: true
										text: qsTr("Rename…")
										onClicked: {
											deviceMenu.close()
											rename.device = modelData
											aliasField.text = modelData.name
											rename.open()
										}
									}
									PanelButton {
										Layout.fillWidth: true
										text: qsTr("Forget…")
										onClicked: {
											deviceMenu.close()
											forget.prompt = Config.speak(qsTr("Forget %1?")).arg(modelData.name)
											const device = modelData
											forget.action = () => device?.forget()
											forget.open()
										}
									}
								}
							}
						}
					}
				}
			}
		}

		Text {
			Layout.fillWidth: true
			visible: root.message !== ""
			text: root.message
			wrapMode: Text.Wrap
			color: Config._.style.widget.fg
		}

		RowLayout {
			Layout.fillWidth: true
			visible: !root.focusedDevice
			Text {
				visible: !!root.adapter
				uiText: qsTr("Discoverable")
			}

			Switch {
				visible: !!root.adapter
				enabled: root.adapter?.enabled ?? false
				Accessible.name: qsTr("Discoverable")
				checked: root.adapter?.discoverable ?? false
				onClicked: {
					if (checked && root.adapter.discoverableTimeout === 0)
						root.adapter.discoverableTimeout = 120
					root.adapter.discoverable = checked
				}
			}
			Item { Layout.fillWidth: true }
			PanelButton {
				text: qsTr("Pairing manager")
				onClicked: {
					const manager = DesktopEntries.byId("blueman-manager")
					if (manager) manager.execute()
					else root.message = qsTr("Install Blueman if you need a separate PIN or passkey pairing agent.")
				}
			}
		}
	}

	BluetoothPairing {
		id: pairing
		onFailed: error => root.message = error
	}
	ConfirmAction { id: forget }
	PanelPopup {
		id: rename
		property var device
		parent: QQC.Overlay.overlay
		anchors.centerIn: parent
		modal: true
		width: Math.min(330, parent?.width ?? 330)
		padding: Config._.style.panel.margins

		function save() {
			if (device) device.name = aliasField.text
			close()
		}

		onOpened: aliasField.forceActiveFocus()

		contentItem: ColumnLayout {
			spacing: Config._.style.widget.margins

			Text { uiText: qsTr("Rename device"); font.bold: true }

			LauncherField {
				id: aliasField
				Layout.fillWidth: true
				placeholderText: Config.speak(qsTr("Device name"))
				onAccepted: rename.save()
			}

			RowLayout {
				Layout.alignment: Qt.AlignRight
				PanelButton { text: qsTr("Cancel"); onClicked: rename.close() }
				PanelButton { text: qsTr("Save"); onClicked: rename.save() }
			}
		}
	}
}
