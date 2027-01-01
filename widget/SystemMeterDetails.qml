import QtQuick
import QtQuick.Layouts
import qs.component
import qs.io
import qs
import "root:/library/Units.mjs" as Units

Item {
	id: root
	required property string metric
	required property string title
	required property BarMeter reading
	readonly property bool memory: metric === "memory"
	readonly property bool ioWait: metric === "io"
	readonly property real idleFraction: (CPUInfo.idleSec - CPUInfo.iowaitSec) / (CPUInfo.totalSec || 1)
	readonly property real margins: Config._.style.panel.margins
	implicitWidth: content.implicitWidth + 2 * margins
	implicitHeight: content.implicitHeight + 2 * margins

	function formatMemory(kib) {
		const reading = Units.byteDisplayParts(kib * 1024)
		return reading.amount + " " + (reading.suffix ? reading.suffix + "iB" : "B")
	}

	function formatPercent(fraction) {
		return qsTr("%1%").arg(Math.floor(Math.max(0, Math.min(1, fraction)) * 100))
	}

	ColumnLayout {
		id: content
		anchors.fill: parent
		anchors.margins: root.margins

		Text {
			Layout.alignment: Qt.AlignLeft
			font.bold: true
			uiText: root.title
		}

		BarMeter {
			Layout.fillWidth: true
			source: root.reading.source
			fraction: root.reading.fraction
			text: root.reading.text
			Accessible.name: qsTr("%1 %2").arg(root.title).arg(text)
		}

		Text {
			Layout.alignment: Qt.AlignLeft
			visible: root.ioWait
			uiText: qsTr("CPU time spent waiting for I/O")
		}

		GridLayout {
			Layout.fillWidth: true
			visible: !root.ioWait
			columns: 2

			Text { Layout.alignment: Qt.AlignLeft; uiText: root.memory ? qsTr("Used") : qsTr("Idle") }
			Text {
				Layout.alignment: Qt.AlignRight
				text: root.memory ? root.formatMemory(MemoryInfo.used) : root.formatPercent(root.idleFraction)
			}
			Text { Layout.alignment: Qt.AlignLeft; uiText: root.memory ? qsTr("Available") : qsTr("I/O wait") }
			Text {
				Layout.alignment: Qt.AlignRight
				text: root.memory ? root.formatMemory(MemoryInfo.free) : root.formatPercent(CPUInfo.iowaitFraction)
			}
			Text { visible: root.memory; Layout.alignment: Qt.AlignLeft; uiText: qsTr("Total") }
			Text { visible: root.memory; Layout.alignment: Qt.AlignRight; text: root.formatMemory(MemoryInfo.total) }
		}
	}
}
