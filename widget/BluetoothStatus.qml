import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.component
import qs

RowLayout {
	id: root
	Layout.fillHeight: true

	required property real maxDeviceWidth
	property Item activeButton: null
	signal panelRequested(Item button, BluetoothDevice device)

	readonly property var connectedDevices: Bluetooth.devices.values
		.filter(device => device.connected)
		.sort((a, b) => a.name.localeCompare(b.name) || a.address.localeCompare(b.address))
	readonly property bool powered: Bluetooth.adapters.values.some(adapter => adapter.enabled)

	function iconForDevice(icon) {
		if (/^audio-(headset|headphones|handsfree)/.test(icon)) return Config.iconUrl("flat/headphones.svg")
		if (/^audio-(speaker|card)/.test(icon)) return Config.iconUrl("flat/speaker_volume_high.svg")
		if (/^input-keyboard/.test(icon)) return Config.iconUrl("flat/keyboard.svg")
		if (/^input-(mouse|touchpad)/.test(icon)) return Config.iconUrl("flat/mouse.svg")
		if (/^input-(gaming|joystick|gamepad)/.test(icon)) return Config.iconUrl("flat/gamepad.svg")
		if (/^(phone|modem)/.test(icon)) return Config.iconUrl("flat/phone.svg")
		return (icon && Quickshell.iconPath(icon, true)) || Config.iconUrl("flat/bluetooth.svg")
	}

	HoverItem {
		id: bluetoothButton
		Layout.fillHeight: true
		Accessible.name: qsTr("Bluetooth settings")
		Accessible.description: root.powered ? qsTr("Bluetooth is on") : qsTr("Bluetooth is off")
		active: root.activeButton === bluetoothButton
		toolTip: Accessible.description
		toolTipBelow: false
		onClicked: root.panelRequested(bluetoothButton, null)

		Image {
			anchors.centerIn: parent
			sourceSize: Qt.size(Config._.style.trayStatus.iconSize, Config._.style.trayStatus.iconSize)
			opacity: Config._.iconOpacity * (root.powered ? 1 : 0.55)
			source: Config.iconUrl("flat/bluetooth.svg")
		}
	}

	Flickable {
		id: devices
		visible: root.connectedDevices.length > 0
		Layout.preferredWidth: Math.min(deviceRow.implicitWidth, root.maxDeviceWidth)
		Layout.minimumWidth: 0
		Layout.fillHeight: true
		contentWidth: deviceRow.implicitWidth
		contentHeight: height
		boundsBehavior: Flickable.StopAtBounds
		flickableDirection: Flickable.HorizontalFlick
		interactive: contentWidth > width
		clip: true

		WheelHandler {
			enabled: devices.interactive
			onWheel: event => {
				const delta = event.pixelDelta.x || event.pixelDelta.y || (event.angleDelta.x || event.angleDelta.y) / 3
				devices.contentX = Math.max(0, Math.min(devices.contentWidth - devices.width, devices.contentX - delta))
			}
		}

		RowLayout {
			id: deviceRow
			height: devices.height
			spacing: Config._.style.widget.margins

			Repeater {
				// Keeps the buttons of the devices that stay, so that their open panel does too.
				model: ScriptModel { values: root.connectedDevices }

				HoverItem {
					id: device
					required property BluetoothDevice modelData
					Layout.fillHeight: true
					contentMargin: 0
					background: null
					active: root.activeButton === device
					readonly property string name: modelData.name || modelData.address
					readonly property string batteryText: modelData.batteryAvailable
						? qsTr("%1%").arg(Math.round(modelData.battery * 100)) : ""
					Accessible.name: name
					Accessible.description: batteryText ? qsTr("%1 battery").arg(batteryText) : ""
					toolTip: batteryText ? qsTr("%1 · %2 battery").arg(name).arg(batteryText) : name
					toolTipBelow: false
					onClicked: root.panelRequested(device, modelData)

					BarMeter {
						anchors.fill: parent
						source: root.iconForDevice(device.modelData.icon)
						showMeter: device.modelData.batteryAvailable
						reservePercentage: showMeter
						fraction: device.modelData.battery
						text: device.batteryText
					}
				}
			}
		}
	}
}
