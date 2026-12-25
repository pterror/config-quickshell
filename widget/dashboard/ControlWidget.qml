import QtQuick
import Quickshell
import qs.component
import qs.io

// A control of the user's choice that drives something of their choice.
DashboardWidget {
	id: root
	implicitWidth: Math.max(160, driven.implicitWidth + 2 * contentMargins)
	preferredContentHeight: Math.max(48, driven.implicitHeight + 2 * contentMargins)

	readonly property string kind: Controls.kinds.find(kind => Controls.targets[kind].includes(settings.drives)) ?? "value"

	settingsFields: [
		{
			key: "drives", label: qsTr("What it does"), defaultValue: "Volume",
			choices: [].concat(...Controls.kinds.map(kind => Controls.targets[kind])).map(name => ({ label: Controls.label(name), value: name })),
		},
		{ key: "control", label: qsTr("Control"), defaultValue: "", choices: Controls.choices(kind, qsTr("Plain")) },
	]

	DrivenControl {
		id: driven
		anchors.fill: parent
		drives: root.settings.drives || "Volume"
		control: root.settings.control ?? ""
		// The overlay that the widget is on belongs to one screen.
		screen: root.Screen.name ? Quickshell.screens.find(screen => screen.name === root.Screen.name) ?? null : null
	}
}
