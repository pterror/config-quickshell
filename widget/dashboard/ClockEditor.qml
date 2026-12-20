import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell.Io
import qs
import qs.component

ColumnLayout {
	id: root

	required property string zoneDirectory
	required property string mode
	property var settings: ({})
	property var field: null
	property string fieldText: ""
	property bool canRemove: false
	property bool searchingZone: false
	readonly property bool editingZone: mode === "field" && field?.type === "zone"
	readonly property bool editingText: mode === "field" && (field?.type === "text" || field?.type === "label")
	readonly property string title: mode === "add" ? qsTr("Add to clock") : qsTr("Clock")
	readonly property var style: Config._.style
	readonly property string zoneId: settings.timeZone ?? ""
	readonly property string zoneLabel: zoneId ? zoneId.replace(/_/g, " ") : qsTr("Local time")
	readonly property var formats: {
		if (field?.type === "time") return [
			{ name: qsTr("System"), format: "system" },
			{ name: qsTr("12 h"), pattern: "h:mm AP" },
			{ name: qsTr("24 h"), pattern: "HH:mm" },
			{ name: qsTr("12 h + seconds"), pattern: "h:mm:ss AP" },
			{ name: qsTr("24 h + seconds"), pattern: "HH:mm:ss" },
		]
		if (field?.type === "date") return [
			{ name: qsTr("Short"), format: "short" },
			{ name: qsTr("Long"), format: "long" },
			{ name: qsTr("Weekday"), pattern: "dddd, d MMM" },
			{ name: qsTr("ISO"), pattern: "yyyy-MM-dd" },
			{ name: qsTr("Abbreviated weekday"), pattern: "ddd" },
			{ name: qsTr("Abbreviated month"), pattern: "MMM" },
			{ name: qsTr("Day and month"), pattern: "d MMM" },
		]
		if (field?.type === "zone") return [
			{ name: qsTr("Full name"), format: "full" },
			{ name: qsTr("City"), format: "city" },
			{ name: qsTr("Abbreviation"), format: "abbreviation" },
			{ name: qsTr("UTC offset"), format: "offset" },
		]
		return []
	}

	signal settingChanged(string key, var value)
	signal fieldAdded(var field)
	signal fieldUpdated(var patch)
	signal fieldRemoved()
	signal textRequested(bool isNew)
	signal closeRequested()
	signal dismissed()

	spacing: style.widget.margins

	function prepare() {
		searchingZone = editingZone
		typeChoices.ensurePolished()
		formatChoices.ensurePolished()
	}

	onModeChanged: searchingZone = editingZone
	onEditingZoneChanged: if (editingZone) searchingZone = true

	Process {
		running: true
		command: ["sh", "-c", 'if [ -r "$TZDIR/zone.tab" ]; then cat "$TZDIR/zone.tab"; else cat /usr/share/zoneinfo/zone.tab; fi']
		environment: ({ TZDIR: root.zoneDirectory })
		stdout: StdioCollector { id: zoneTable }
	}

	GridLayout {
		id: typeChoices
		Layout.fillWidth: true
		columns: 2
		columnSpacing: root.style.widget.margins
		rowSpacing: root.style.widget.margins

		Repeater {
			model: [
				{ name: qsTr("Time"), type: "time" },
				{ name: qsTr("Date"), type: "date" },
				{ name: qsTr("Zone label"), type: "zone" },
				{ name: qsTr("Text"), type: "text" },
			]

			Choice {
				required property var modelData
				caption: qsTr("Add %1").arg(modelData.name)
				onClicked: {
					if (modelData.type === "text") {
						root.textRequested(true)
						root.closeRequested()
					} else root.fieldAdded({ type: modelData.type })
				}
			}
		}
	}

	RowLayout {
		visible: root.mode === "clock"
		Layout.fillWidth: true

		Text {
			Layout.fillWidth: true
			text: qsTr("Alignment")
		}

		Repeater {
			model: [
				{ name: qsTr("Left"), value: "left" },
				{ name: qsTr("Center"), value: "center" },
				{ name: qsTr("Right"), value: "right" },
			]

			Choice {
				required property var modelData
				caption: modelData.name
				selected: (root.settings.alignment ?? "center") === modelData.value
				onClicked: root.settingChanged("alignment", modelData.value)
			}
		}
	}

	Choice {
		visible: root.mode === "clock" || root.editingZone
		Layout.fillWidth: true
		caption: qsTr("Time zone: %1").arg(root.zoneLabel)
		selected: root.searchingZone
		onClicked: root.searchingZone = !root.searchingZone
	}

	ColumnLayout {
		visible: root.searchingZone && (root.mode === "clock" || root.editingZone)
		Layout.fillWidth: true

		readonly property var matches: {
			const parts = zoneSearch.text.trim().toLowerCase().split(/\s+/)
			const values = zoneTable.text.split("\n").filter(line => line && !line.startsWith("#"))
				.map(line => line.split("\t")[2]).filter(zone => zone && zone !== "UTC")
			if (root.zoneId && root.zoneId !== "UTC") values.push(root.zoneId)
			return [{ id: "", name: qsTr("Local time") }, { id: "UTC", name: "UTC" }]
				.concat([...new Set(values)].sort().map(id => ({ id, name: id.replace(/_/g, " ") })))
				.filter(zone => parts.every(part => zone.name.toLowerCase().includes(part) || zone.id.toLowerCase().includes(part)))
		}

		function choose(zone) {
			if (!zone) return
			root.settingChanged("timeZone", zone.id)
			root.searchingZone = false
		}

		id: zoneBrowser

		LauncherField {
			id: zoneSearch
			Layout.fillWidth: true
			placeholderText: qsTr("Search time zones")
			Accessible.name: placeholderText
			onVisibleChanged: if (visible) {
				clear()
				forceActiveFocus()
			}
			onTextChanged: zoneResults.currentIndex = 0
			onAccepted: zoneBrowser.choose(zoneBrowser.matches[zoneResults.currentIndex])
			Keys.onDownPressed: zoneResults.incrementCurrentIndex()
			Keys.onUpPressed: zoneResults.decrementCurrentIndex()
		}

		ListView {
			id: zoneResults
			Layout.fillWidth: true
			Layout.preferredHeight: 132
			clip: true
			boundsBehavior: Flickable.StopAtBounds
			model: zoneBrowser.visible ? zoneBrowser.matches : []
			QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: root.style.primaryFg }

			delegate: Choice {
				required property var modelData
				required property int index
				width: ListView.view.width
				caption: modelData.name
				selected: index === zoneResults.currentIndex
				onClicked: zoneBrowser.choose(modelData)
			}

			Text {
				anchors.centerIn: parent
				visible: zoneResults.count === 0
				text: qsTr("No matching time zones")
			}
		}
	}

	GridLayout {
		id: formatChoices
		visible: root.mode === "field" && root.formats.length > 0
		Layout.fillWidth: true
		columns: 2
		columnSpacing: root.style.widget.margins
		rowSpacing: root.style.widget.margins

		Repeater {
			model: root.formats

			Choice {
				required property var modelData
				caption: modelData.name
				selected: !root.field?.alias && (modelData.pattern
					? root.field?.pattern === modelData.pattern
					: !root.field?.pattern && (root.field?.format || (root.editingZone ? "full" : "")) === modelData.format)
				onClicked: root.fieldUpdated({
					pattern: modelData.pattern ?? "",
					format: modelData.format ?? "",
					alias: "",
				})
			}
		}
	}

	LauncherField {
		visible: root.editingZone
		Layout.fillWidth: true
		placeholderText: qsTr("Custom zone label")
		Accessible.name: placeholderText
		text: root.editingZone ? root.field.alias ?? "" : ""
		onTextEdited: root.fieldUpdated({ alias: text })
	}

	Choice {
		visible: root.editingText
		caption: qsTr("Edit on clock")
		onClicked: {
			root.textRequested(false)
			root.closeRequested()
		}
	}

	Choice {
		visible: root.mode === "field" && root.canRemove
		caption: qsTr("Remove field")
		onClicked: root.fieldRemoved()
	}

	component Choice: HoverItem {
		id: button
		required property string caption
		property bool selected: false
		active: selected || activeFocus
		Accessible.name: caption

		Text {
			width: Math.min(implicitWidth, parent.width)
			elide: Text.ElideRight
			text: button.caption
		}
	}
}
