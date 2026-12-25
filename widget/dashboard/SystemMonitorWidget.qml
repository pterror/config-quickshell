import QtQuick
import QtQuick.Layouts
import qs.component
import qs.io
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 224
	minimumContentHeight: content.implicitHeight + 2 * contentMargins
	preferredContentHeight: Math.max(138, minimumContentHeight)
	settingsFields: [
		{ key: "showCpu", label: qsTr("CPU usage"), type: "toggle", defaultValue: true },
		{ key: "showIo", label: qsTr("I/O wait"), type: "toggle" },
		{ key: "showMemory", label: qsTr("Memory usage"), type: "toggle", defaultValue: true },
	]

	ColumnLayout {
		id: content
		anchors.fill: parent

		BarMeter {
			Layout.fillWidth: true
			visible: root.settings.showCpu ?? true
			source: Config.iconUrl("flat/cpu.svg")
			fraction: CPUInfo.activeSec / (CPUInfo.totalSec || 1)
			text: qsTr("CPU · %1%").arg(Math.floor(fillFraction * 100))
			color: root.configuredColor("textColor", Config._.style.widget.fg)
			font.pointSize: root.configuredTextSize()
		}

		BarMeter {
			Layout.fillWidth: true
			visible: root.settings.showIo === true
			source: Config.iconUrl("flat/disk_io.svg")
			fraction: CPUInfo.iowaitFraction
			text: qsTr("I/O wait · %1%").arg(Math.floor(fillFraction * 100))
			color: root.configuredColor("textColor", Config._.style.widget.fg)
			font.pointSize: root.configuredTextSize()
		}

		BarMeter {
			Layout.fillWidth: true
			visible: root.settings.showMemory ?? true
			source: Config.iconUrl("flat/memory.svg")
			fraction: MemoryInfo.used / (MemoryInfo.total || 1)
			text: qsTr("Memory · %1%").arg(Math.floor(fillFraction * 100))
			color: root.configuredColor("textColor", Config._.style.widget.fg)
			font.pointSize: root.configuredTextSize()
		}

		Text {
			Layout.fillWidth: true
			visible: root.settings.showCpu === false && root.settings.showMemory === false && root.settings.showIo !== true
			text: qsTr("Enable a reading in settings")
			font.pointSize: root.configuredTextSize()
			color: root.configuredColor("textColor", Config._.style.widget.fg)
		}
	}
}
