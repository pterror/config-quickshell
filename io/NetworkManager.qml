pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
	readonly property var devices: Networking.devices.values.filter(device => device.nmManaged)
	readonly property var wifiDevices: devices.filter(device => device.type === DeviceType.Wifi)
	readonly property var wiredDevices: devices.filter(device => device.type === DeviceType.Wired)
	readonly property var wifi: wifiDevices.find(device => device.connected) ?? wifiDevices[0] ?? null
	readonly property var ethernet: wiredDevices.find(device => device.connected) ?? wiredDevices[0] ?? null
	readonly property var accessPoint: wifi?.networks.values.find(network => network.connected) ?? null
	readonly property bool ethernetConnected: ethernet?.connected ?? false
	readonly property bool wifiConnected: !!accessPoint || StandaloneWifi.connected
	readonly property bool connected: ethernetConnected || wifiConnected
	readonly property string network: (ethernetConnected ? ethernet.network?.name : accessPoint?.name)
		|| StandaloneWifi.currentName
	readonly property string interface_: (ethernetConnected ? ethernet.name : accessPoint ? wifi.name : "")
		|| StandaloneWifi.connectedAdapter?.interface || StandaloneWifi.interfaceName || ethernet?.name || wifi?.name || ""
	readonly property int strength: accessPoint ? Math.round(accessPoint.signalStrength * 100) : StandaloneWifi.strength
}
