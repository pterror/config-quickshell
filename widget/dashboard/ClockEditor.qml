import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell.Io
import qs
import qs.component

// Chooses a clock's time zone, the one setting that can't be edited on the clock itself.
ColumnLayout {
	id: root

	required property string zoneDirectory
	property var settings: ({})
	readonly property string title: qsTr("Time zone")
	readonly property var style: Config._.style
	readonly property string zoneId: settings.timeZone ?? ""

	signal settingChanged(string key, var value)
	signal closeRequested()

	readonly property var matches: {
		const parts = zoneSearch.text.trim().toLowerCase().split(/\s+/)
		const values = zoneTable.text.split("\n").filter(line => line && !line.startsWith("#"))
			.map(line => line.split("\t")[2]).filter(zone => zone && zone !== "UTC")
		if (zoneId && zoneId !== "UTC") values.push(zoneId)
		return [{ id: "", name: qsTr("Local time") }, { id: "UTC", name: "UTC" }]
			.concat([...new Set(values)].sort().map(id => ({ id, name: id.replace(/_/g, " ") })))
			.filter(zone => parts.every(part => zone.name.toLowerCase().includes(part) || zone.id.toLowerCase().includes(part)))
	}

	function choose(zone) {
		if (!zone) return
		settingChanged("timeZone", zone.id)
		closeRequested()
	}

	spacing: style.widget.margins

	Process {
		running: true
		command: ["sh", "-c", 'if [ -r "$TZDIR/zone.tab" ]; then cat "$TZDIR/zone.tab"; else cat /usr/share/zoneinfo/zone.tab; fi']
		environment: ({ TZDIR: root.zoneDirectory })
		stdout: StdioCollector { id: zoneTable }
	}

	LauncherField {
		id: zoneSearch
		Layout.fillWidth: true
		placeholderText: Config.speak(qsTr("Search time zones"))
		Accessible.name: placeholderText
		Component.onCompleted: Qt.callLater(forceActiveFocus)
		onTextChanged: zoneResults.currentIndex = 0
		onAccepted: root.choose(root.matches[zoneResults.currentIndex])
		Keys.onDownPressed: zoneResults.incrementCurrentIndex()
		Keys.onUpPressed: zoneResults.decrementCurrentIndex()
	}

	ListView {
		id: zoneResults
		Layout.fillWidth: true
		Layout.preferredHeight: 220
		clip: true
		boundsBehavior: Flickable.StopAtBounds
		model: root.matches
		QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: root.style.primaryFg }

		delegate: HoverItem {
			id: choice
			required property var modelData
			required property int index
			width: ListView.view.width
			active: index === zoneResults.currentIndex || modelData.id === root.zoneId
			Accessible.name: modelData.name
			onClicked: root.choose(modelData)

			Text {
				width: Math.min(implicitWidth, parent.width)
				elide: Text.ElideRight
				text: choice.modelData.name
			}
		}

		Text {
			anchors.centerIn: parent
			visible: zoneResults.count === 0
			uiText: qsTr("No matching time zones")
		}
	}
}
