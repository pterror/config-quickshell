import QtQuick
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	implicitWidth: 260
	preferredContentHeight: Math.max(title.implicitHeight + contentMargins * 2, 40)
	customizeText: true
	settingsFields: [
		{ key: "showApplication", label: qsTr("Show application ID"), type: "toggle" },
		{ key: "lowercase", label: qsTr("Lowercase title"), type: "toggle" },
	]

	ActiveWindowTitle {
		id: title
		anchors.fill: parent
		verticalAlignment: Text.AlignVCenter
		showApplication: root.settings.showApplication === true
		lowercase: root.settings.lowercase === true
		placeholder: qsTr("No active window")
		font.pointSize: root.configuredTextSize()
		color: root.configuredColor("textColor", Config._.style.widget.fg)
	}
}
