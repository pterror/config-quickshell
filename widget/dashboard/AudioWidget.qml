import QtQuick
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 248
	minimumContentWidth: Math.max(implicitWidth, labelMetrics.advanceWidth + 100)
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: Math.max(144, controls.implicitHeight + 2 * contentMargins)

	TextMetrics {
		id: labelMetrics
		font.family: Config._.font.family
		font.pointSize: root.partSize("labels", root.configuredTextSize())
		font.bold: true
		text: Config.speak(qsTr("Microphone"))
	}

	VolumeControls {
		id: controls
		anchors.fill: parent
		contentMargins: 0
		widget: root
	}
}
