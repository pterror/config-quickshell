import QtQuick
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 248
	minimumContentWidth: implicitWidth
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: Math.max(144, controls.implicitHeight + 2 * contentMargins)

	VolumeControls {
		id: controls
		anchors.fill: parent
		contentMargins: 0
		labelPointSize: root.configuredTextSize()
		labelColor: root.configuredColor("textColor", Config._.style.widget.fg)
	}
}
