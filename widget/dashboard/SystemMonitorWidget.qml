import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.component
import qs.io
import qs

DashboardWidget {
	implicitWidth: 224
	preferredContentHeight: 138

	ColumnLayout {
		anchors.fill: parent
		spacing: 4

		Repeater {
			model: [qsTr("CPU"), qsTr("Memory")]

			ColumnLayout {
				required property string modelData
				required property int index
				readonly property real usage: index === 0
					? CPUInfo.activeSec / (CPUInfo.totalSec || 1)
					: MemoryInfo.used / (MemoryInfo.total || 1)
				readonly property real fraction: Math.max(0, Math.min(1, usage))
				Layout.fillWidth: true
				spacing: 2

				Text {
					text: qsTr("%1 · %2%").arg(parent.modelData).arg(Math.round(parent.fraction * 100))
					color: Config._.style.panel.fg
				}

				QQC.ProgressBar {
					Layout.fillWidth: true
					value: parent.fraction
					Accessible.name: parent.modelData
				}
			}
		}
	}
}
