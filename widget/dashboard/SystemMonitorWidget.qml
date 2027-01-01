import QtQuick
import QtQuick.Layouts
import qs.component
import qs.io
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 224
	minimumContentWidth: Math.max(160, content.implicitWidth + 2 * contentMargins)
	minimumContentHeight: content.implicitHeight + 2 * contentMargins
	preferredContentHeight: Math.max(138, minimumContentHeight)
	settingsFields: [
		{ key: "showCpu", label: qsTr("CPU usage"), type: "toggle", defaultValue: true },
		{ key: "showIo", label: qsTr("I/O wait"), type: "toggle" },
		{ key: "showMemory", label: qsTr("Memory usage"), type: "toggle", defaultValue: true },
	]

	component Meter: BarMeter {
		id: meter
		required property string widgetPart
		readonly property real defaultSize: root.configuredTextSize()
		readonly property color defaultColor: Config._.style.widget.fg
		color: root.partColor(widgetPart, defaultColor)
		font.pointSize: root.partSize(widgetPart, defaultSize)

		PartOutline {
			widget: root
			part: meter.widgetPart
		}
	}

	ColumnLayout {
		id: content
		anchors.fill: parent

		Meter {
			widgetPart: "cpu"
			Layout.fillWidth: true
			visible: root.settings.showCpu ?? true
			source: Config.iconUrl("flat/cpu.svg")
			fraction: CPUInfo.activeSec / (CPUInfo.totalSec || 1)
			uiText: qsTr("CPU · %1%").arg(Math.floor(fillFraction * 100))
		}

		Meter {
			widgetPart: "io"
			Layout.fillWidth: true
			visible: root.settings.showIo === true
			source: Config.iconUrl("flat/disk_io.svg")
			fraction: CPUInfo.iowaitFraction
			uiText: qsTr("I/O wait · %1%").arg(Math.floor(fillFraction * 100))
		}

		Meter {
			widgetPart: "memory"
			Layout.fillWidth: true
			visible: root.settings.showMemory ?? true
			source: Config.iconUrl("flat/memory.svg")
			fraction: MemoryInfo.used / (MemoryInfo.total || 1)
			uiText: qsTr("Memory · %1%").arg(Math.floor(fillFraction * 100))
		}

		WidgetText {
			widget: root
			widgetPart: "message"
			Layout.fillWidth: true
			visible: root.settings.showCpu === false && root.settings.showMemory === false && root.settings.showIo !== true
			uiText: qsTr("Enable a reading in settings")
		}
	}
}
