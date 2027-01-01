import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.component
import qs
import qs.io

Item {
	id: root
	implicitWidth: 420
	implicitHeight: 430

	property bool active: visible
	property string selectedInterface: ""
	property string message: ""
	property var pendingNetwork: null
	property var standaloneTarget: null
	property bool hiddenNetwork: false
	property bool creatingHotspot: false
	property string hotspotPassword: ""
	readonly property var wifi: NetworkManager.wifiDevices.find(device => device.name === selectedInterface)
		?? NetworkManager.wifi
	readonly property var wired: NetworkManager.ethernet
	readonly property var standalone: StandaloneWifi.adapter
	readonly property bool standalonePowered: standalone?.radio
		? !standalone.radio.soft && !standalone.radio.hard : standalone?.powered ?? true
	readonly property bool managed: Networking.backend === NetworkBackendType.NetworkManager
	readonly property var networks: {
		const list = wifi?.networks.values.slice() ?? []
		return list.filter(network => network.name).sort((a, b) =>
			Number(b.connected) - Number(a.connected) || Number(b.known) - Number(a.known)
			|| a.name.localeCompare(b.name))
	}

	function personal(security) {
		return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(security)
	}

	function connectNetwork(network) {
		message = ""
		creatingHotspot = false
		if (!enteringPassword) {
			standaloneTarget = null
			hiddenNetwork = false
		}
		if (network.connected) {
			network.disconnect()
		} else if (network.known || [WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security)) {
			pendingNetwork = network
			network.connect()
		} else if (personal(network.security)) {
			pendingNetwork = network
			standaloneTarget = null
			hiddenNetwork = false
			passwordField.clear()
			passwordField.forceActiveFocus()
		} else {
			message = Config.speak(qsTr("Open Advanced settings to configure this network’s authentication."))
		}
	}

	function submitPassword() {
		const password = passwordField.text
		if (standaloneTarget || hiddenNetwork) {
			const target = standaloneTarget ?? { ssid: ssidField.text, security: securityField.currentText }
			const action = creatingHotspot ? "nm-hotspot" : managed ? "nm-join" : "join"
			StandaloneWifi.run(action, { ssid: target.ssid, security: target.security, path: target.path,
				password, hidden: hiddenNetwork, interface: managed ? wifi.name : StandaloneWifi.interfaceName })
			creatingHotspot = false
			standaloneTarget = null
			hiddenNetwork = false
		} else if (pendingNetwork) {
			pendingNetwork.connectWithPsk(password)
		}
		passwordField.clear()
	}

	property bool enteringPassword: false
	onActiveChanged: if (!active) {
		enteringPassword = false
		hotspotPassword = ""
		passwordField.clear()
	}

	Connections {
		target: StandaloneWifi
		function onHotspotCreated(password) {
			if (root.active) root.hotspotPassword = password
		}
	}

	Connections {
		target: root.pendingNetwork
		function onConnectionFailed(reason) {
			if (reason === ConnectionFailReason.NoSecrets && root.personal(root.pendingNetwork.security)) {
				root.enteringPassword = true
				root.creatingHotspot = false
				root.hiddenNetwork = false
				root.standaloneTarget = null
				passwordField.forceActiveFocus()
			}
			root.message = qsTr("Connection failed (%1).").arg(ConnectionFailReason.toString(reason))
		}
		function onConnectedChanged() {
			if (root.pendingNetwork?.connected) {
				root.message = ""
				root.enteringPassword = false
			}
		}
	}

	Binding {
		target: StandaloneWifi
		property: "active"
		value: root.active && !root.managed
	}

	Binding {
		when: root.active && !!root.wifi
		target: root.wifi
		property: "scannerEnabled"
		value: Networking.wifiEnabled && root.wifi?.mode === WifiDeviceMode.Station
		restoreMode: Binding.RestoreBindingOrValue
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		RowLayout {
			Layout.fillWidth: true
			Text { uiText: qsTr("Wi-Fi"); font.bold: true }
			Switch {
				visible: root.managed
				Accessible.name: qsTr("Wi-Fi")
				checked: Networking.wifiEnabled
				enabled: Networking.wifiHardwareEnabled
				onClicked: Networking.wifiEnabled = checked
			}
			Switch {
				visible: ["iwd", "ConnMan"].includes(root.standalone?.backend) || !!root.standalone?.radio
				Accessible.name: qsTr("Wi-Fi")
				checked: root.standalonePowered
				enabled: !StandaloneWifi.busy && !root.standalone?.radio?.hard
				onClicked: StandaloneWifi.run("power", { powered: checked })
			}
			Item { Layout.fillWidth: true }

			PanelButton {
				visible: !!root.standalone
				text: qsTr("Scan")
				enabled: !StandaloneWifi.busy && root.standalonePowered
				onClicked: StandaloneWifi.run("scan")
			}
		}

		ComboBox {
			Layout.fillWidth: true
			visible: (root.managed ? NetworkManager.wifiDevices.length : StandaloneWifi.adapters.length) > 1
			model: root.managed ? NetworkManager.wifiDevices.map(device => device.name)
				: StandaloneWifi.adapters.map(adapter => adapter.interface)
			currentIndex: model.indexOf(root.managed ? root.wifi?.name : StandaloneWifi.interfaceName)
			onActivated: {
				root.enteringPassword = false
				root.hotspotPassword = ""
				passwordField.clear()
				if (root.managed) root.selectedInterface = currentText
				else StandaloneWifi.selectedInterface = currentText
			}
			Accessible.name: qsTr("Wi-Fi adapter")
		}

		Text {
			Layout.fillWidth: true
			visible: text !== ""
			wrapMode: Text.Wrap
			color: Config._.style.widget.fg
			text: root.managed
				? !Networking.wifiHardwareEnabled ? Config.speak(qsTr("Wi-Fi is blocked by hardware"))
				: !Networking.wifiEnabled ? Config.speak(qsTr("Wi-Fi is off"))
				: !root.wifi ? Config.speak(qsTr("No managed Wi-Fi adapter"))
				: Networking.connectivity === NetworkConnectivity.Portal ? Config.speak(qsTr("This network requires browser sign-in"))
				: ""
				: root.standalone ? !root.standalonePowered ? Config.speak(qsTr("Wi-Fi is off"))
				: [root.standalone.backend, root.standalone.interface].filter(Boolean).join(" · ")
				: StandaloneWifi.diagnostic || Config.speak(qsTr("No supported Wi-Fi adapter found"))
		}

		PanelButton {
			visible: root.managed && Networking.connectivity === NetworkConnectivity.Portal
			text: qsTr("Open network sign-in")
			enabled: !portal.running
			onClicked: portal.running = true
		}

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
					model: root.managed && Networking.wifiEnabled ? root.networks : []
					delegate: RowLayout {
						required property var modelData
						Layout.fillWidth: true
						Text {
							Layout.fillWidth: true
							color: Config._.style.widget.fg
							textFormat: Text.PlainText
							elide: Text.ElideRight
							text: modelData.name + (modelData.connected ? Config.speak(qsTr(" · Connected"))
								: modelData.known ? Config.speak(qsTr(" · Saved")) : "")
						}
						Text {
							color: Config._.style.widget.fg
							text: (modelData.security === WifiSecurityType.Open ? Config.speak(qsTr("Open")) + " · " : "")
								+ Math.round(modelData.signalStrength * 100) + "%"
						}
						PanelButton {
							text: modelData.stateChanging ? qsTr("Working…")
								: modelData.connected ? qsTr("Disconnect") : qsTr("Connect")
							enabled: !modelData.stateChanging
							onClicked: {
								root.enteringPassword = !modelData.connected && !modelData.known && root.personal(modelData.security)
								root.connectNetwork(modelData)
							}
						}
						PanelButton {
							visible: modelData.known
							text: qsTr("Forget")
							onClicked: {
								forget.prompt = Config.speak(qsTr("Forget %1?")).arg(modelData.name)
								const network = modelData
								forget.action = () => network?.forget()
								forget.open()
							}
						}
					}
				}

				Repeater {
					model: root.standalone?.saved ?? []
					delegate: RowLayout {
						required property var modelData
						readonly property bool connected: root.standalone.connected && modelData.flags.includes("[CURRENT]")
						Layout.fillWidth: true
						Text {
							Layout.fillWidth: true
							text: modelData.ssid + (parent.connected ? Config.speak(qsTr(" · Connected")) : Config.speak(qsTr(" · Saved")))
							textFormat: Text.PlainText
							elide: Text.ElideRight
							color: Config._.style.widget.fg
						}
						PanelButton {
							text: parent.connected ? qsTr("Disconnect") : qsTr("Connect")
							enabled: !StandaloneWifi.busy && root.standalonePowered
							onClicked: StandaloneWifi.run(parent.connected ? "disconnect" : "connect", { id: modelData.id })
						}
						PanelButton {
							text: qsTr("Forget")
							enabled: !StandaloneWifi.busy
							onClicked: {
								forget.prompt = Config.speak(qsTr("Forget %1?")).arg(modelData.ssid)
								const id = modelData.id
								const adapter = root.standalone.interface
								forget.action = () => StandaloneWifi.run("forget", { id, interface: adapter })
								forget.open()
							}
						}
					}
				}

				Repeater {
					model: (root.standalone?.networks ?? [])
						.filter(network => network.saved !== undefined ? !network.saved
							: !root.standalone.saved.some(saved => saved.ssid === network.ssid))
						.sort((a, b) => b.strength - a.strength)
					delegate: RowLayout {
						required property var modelData
						Layout.fillWidth: true
						Text {
							Layout.fillWidth: true
							text: modelData.ssid
							textFormat: Text.PlainText
							elide: Text.ElideRight
							color: Config._.style.widget.fg
						}
						Text { text: modelData.security + " · " + modelData.strength + "%"; color: Config._.style.panel.fg }
						PanelButton {
							text: qsTr("Connect")
							enabled: !StandaloneWifi.busy && root.standalonePowered && modelData.security !== "Unsupported"
							onClicked: {
								if (modelData.security === "Open") {
									root.enteringPassword = false
									passwordField.clear()
									StandaloneWifi.run("join", modelData)
								} else {
									root.hiddenNetwork = false
									root.creatingHotspot = false
									root.standaloneTarget = modelData
									root.enteringPassword = true
									passwordField.clear()
									passwordField.forceActiveFocus()
								}
							}
						}
					}
				}
			}
		}

		RowLayout {
			visible: root.enteringPassword && root.hiddenNetwork
			Layout.fillWidth: true
			LauncherField {
				id: ssidField
				Layout.fillWidth: true
				placeholderText: Config.speak(qsTr("Network name"))
				onAccepted: {
					if (passwordField.visible) passwordField.forceActiveFocus()
					else if (submit.enabled) submit.clicked()
				}
			}
			ComboBox {
				id: securityField
				visible: !root.creatingHotspot
				model: ["WPA2", "WPA3", "Open"]
				Accessible.name: qsTr("Network security")
			}
		}

		RowLayout {
			visible: root.enteringPassword
			Layout.fillWidth: true
			LauncherField {
				id: passwordField
				visible: !root.creatingHotspot && (!root.hiddenNetwork || securityField.currentText !== "Open")
				Layout.fillWidth: true
				echoMode: TextInput.Password
				inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
				placeholderText: Config.speak(qsTr("Password"))
				onAccepted: if (submit.enabled) submit.clicked()
			}
			PanelButton {
				id: submit
				text: root.creatingHotspot ? qsTr("Start hotspot") : qsTr("Join")
				enabled: (!root.hiddenNetwork || ssidField.text.length > 0)
					&& (!passwordField.visible || passwordField.text.length > 0) && !StandaloneWifi.busy
				onClicked: {
					root.enteringPassword = false
					root.submitPassword()
				}
			}
			PanelButton {
				text: qsTr("Cancel")
				onClicked: {
					root.enteringPassword = false
					passwordField.clear()
				}
			}
		}

		Text {
			Layout.fillWidth: true
			visible: text !== ""
			text: StandaloneWifi.busy ? Config.speak(qsTr("Applying Wi-Fi changes…"))
				: StandaloneWifi.error || root.message || StandaloneWifi.notice
			textFormat: Text.PlainText
			wrapMode: Text.Wrap
			color: Config._.style.widget.fg
		}

		Text {
			Layout.fillWidth: true
			visible: text !== ""
			text: root.hotspotPassword ? Config.speak(qsTr("Hotspot password: %1")).arg(root.hotspotPassword) : ""
			color: Config._.style.widget.fg
		}

		RowLayout {
			Layout.fillWidth: true
			Text {
				Layout.fillWidth: true
				elide: Text.ElideRight
				color: Config._.style.widget.fg
				textFormat: Text.PlainText
				text: root.wired?.connected ? Config.speak(qsTr("Ethernet · %1")).arg(root.wired.name)
					: root.standalone?.ip || root.wifi?.name || ""
			}
			PanelButton {
				visible: (!!root.standalone && root.standalone.backend !== "ConnMan") || !!root.wifi
				enabled: !StandaloneWifi.busy && (root.managed ? Networking.wifiEnabled : root.standalonePowered)
				text: qsTr("Join hidden…")
				onClicked: {
					root.standaloneTarget = null
					root.creatingHotspot = false
					root.hiddenNetwork = true
					root.enteringPassword = true
					passwordField.clear()
					ssidField.clear()
					ssidField.forceActiveFocus()
				}
			}
			PanelButton {
				visible: root.managed && !!root.wifi
				enabled: !StandaloneWifi.busy && Networking.wifiEnabled
				text: root.wifi?.mode === WifiDeviceMode.AccessPoint ? qsTr("Stop hotspot") : qsTr("Hotspot…")
				onClicked: {
					if (root.wifi.mode === WifiDeviceMode.AccessPoint) {
						root.wifi.disconnect()
						root.hotspotPassword = ""
					} else {
						root.standaloneTarget = null
						root.creatingHotspot = true
						root.hiddenNetwork = true
						root.enteringPassword = true
						passwordField.clear()
						ssidField.clear()
						ssidField.forceActiveFocus()
					}
				}
			}
			PanelButton {
				visible: !!root.wired?.connected || !!root.wifi?.connected || !!root.standalone?.connected
				text: qsTr("Details")
				onClicked: details.open()
			}
			PanelButton {
				visible: root.managed
				text: qsTr("Advanced settings")
				onClicked: {
					const editor = DesktopEntries.byId("nm-connection-editor")
					if (editor) editor.execute()
					else root.message = qsTr("Install nm-connection-editor for hidden networks, VPNs, and advanced profiles.")
				}
			}
		}
	}

	Process {
		id: portal
		command: ["busctl", "--system", "--json=short", "get-property", "org.freedesktop.NetworkManager",
			"/org/freedesktop/NetworkManager", "org.freedesktop.NetworkManager", "ConnectivityCheckUri"]
		stdout: StdioCollector { id: portalUri }
		onExited: code => {
			try {
				const uri = code === 0 ? JSON.parse(portalUri.text).data : ""
				if (typeof uri === "string" && /^https?:\/\//i.test(uri)) {
					Qt.openUrlExternally(uri)
					return
				}
			} catch (error) {
				// Fall through to a status message if the daemon returned no usable URI.
			}
			root.message = qsTr("NetworkManager did not provide a sign-in URL.")
		}
	}

	NetworkDetails {
		id: details
		managed: root.managed
		interfaceName: root.wifi?.connected ? root.wifi.name : NetworkManager.interface_
		summary: [root.standalone?.ssid, root.standalone?.interface, root.standalone?.ip]
			.filter(Boolean).join("\n")
	}
	ConfirmAction { id: forget }
}
