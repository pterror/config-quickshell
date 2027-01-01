import QtQuick
import QtQuick.Layouts
import qs
import qs.component
import qs.component as UI
import qs.io

// The content of the settings window.
Item {
	id: root

	readonly property SettingsTheme theme: SettingsTheme {}
	readonly property SettingsCatalog catalog: SettingsCatalog {}
	readonly property string query: search.text.trim()
	property bool saveFailed: false
	// What the last section reset replaced, as { label, values }, or null.
	property var undo: null
	signal closeRequested()

	function focusSearch() {
		search.forceActiveFocus(Qt.ShortcutFocusReason)
		search.selectAll()
	}

	// `fileError` has its own message.
	function noteSave(success: bool) { saveFailed = !success && !Config.fileError }

	function chosenPaths(section: var): var {
		const paths = []
		for (const group of section?.groups ?? []) {
			for (const row of group.rows) paths.push(...(row.paths ?? [row.path]).filter(path => Config.isChosen(path)))
		}
		return paths
	}

	function resetSection(section: var) {
		const values = {}
		for (const path of chosenPaths(section)) values[path] = Config.get(path)
		noteSave(Config.resetAll(Object.keys(values)))
		undo = { label: section.label, values }
	}

	function showSection() {
		const index = catalog.sections.findIndex(section => section.id === SettingsControl.section)
		if (index >= 0) tabs.currentIndex = index
		search.clear()
	}

	Component.onCompleted: {
		showSection()
		tabs.tabs = catalog.sections.map(section => ({
			label: section.label,
			component: sectionList,
			properties: { sectionId: section.id },
		}))
		focusSearch()
	}

	Connections {
		target: SettingsControl
		function onRequested() { root.showSection() }
	}

	Shortcut { sequences: [StandardKey.Find]; onActivated: root.focusSearch() }
	// Not a Shortcut, which would come before a control that uses Escape itself.
	Keys.onEscapePressed: {
		if (query) search.clear()
		else closeRequested()
	}

	component Banner: Rectangle {
		id: banner
		property alias text: message.uiText
		property alias action: actionButton.text
		signal triggered()
		function focusAction() { actionButton.forceActiveFocus(Qt.TabFocusReason) }
		Layout.fillWidth: true
		implicitHeight: bannerRow.implicitHeight + 2 * root.theme.style.panel.margins
		radius: root.theme.style.widget.radius
		color: root.theme.style.primaryBg
		border.color: root.theme.style.accentFg
		border.width: 1

		RowLayout {
			id: bannerRow
			anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
			anchors.margins: root.theme.style.panel.margins
			spacing: root.theme.style.panel.margins

			UI.Text {
				id: message
				Layout.fillWidth: true
				horizontalAlignment: Text.AlignLeft
				textFormat: Text.PlainText
				wrapMode: Text.Wrap
				theme: root.theme.style
				Accessible.role: Accessible.AlertMessage
				Accessible.name: text
			}

			PanelButton {
				id: actionButton
				theme: root.theme.style
				visible: text !== ""
				onClicked: banner.triggered()
			}
		}
	}

	ColumnLayout {
		anchors.fill: parent
		anchors.margins: root.theme.style.panel.margins * (root.width < 480 ? 1 : 2)
		spacing: root.theme.style.panel.margins

		RowLayout {
			Layout.fillWidth: true
			spacing: root.theme.style.panel.margins

			LauncherField {
				id: search
				theme: root.theme.style
				Layout.fillWidth: true
				Layout.minimumWidth: 0
				placeholderText: Config.speak(qsTr("Search settings"))
				Accessible.name: placeholderText
				onTextChanged: results.contentY = 0
			}

			PanelButton {
				theme: root.theme.style
				Layout.maximumWidth: parent.width * 0.48
				Layout.preferredHeight: search.implicitHeight
				text: root.width < 480 ? qsTr("Report issue…") : qsTr("Report an issue on GitHub…")
				Accessible.name: qsTr("Report an issue on GitHub")
				onClicked: Qt.openUrlExternally("https://github.com/pterror/config-quickshell/issues/new")
			}
		}

		Banner {
			visible: Config.fileError !== ""
			text: qsTr("config.json can't be read, so changes apply for now but aren't being saved. Fix the file to save changes again. (%1)")
				.arg(Config.fileError)
		}

		Banner {
			visible: root.saveFailed
			text: qsTr("The last change couldn't be saved to config.json. Check that the file can be written.")
		}

		ComboBox {
			visible: !root.query && !tabs.showTabs
			theme: root.theme.style
			Layout.fillWidth: true
			wheelEnabled: false
			styleLabels: true
			model: tabs.tabs
			textRole: "label"
			// A new model resets the index.
			onModelChanged: currentIndex = Qt.binding(() => tabs.currentIndex)
			Accessible.name: qsTr("Section")
			onActivated: index => tabs.currentIndex = index
		}

		TabbedView {
			id: tabs
			visible: !root.query
			showTabs: root.width >= 560
			theme: root.theme.style
			Layout.fillWidth: true
			Layout.fillHeight: true
			// Set once, since a new list would reload every tab.
			tabs: []
			onCurrentIndexChanged: SettingsControl.section = root.catalog.sections[currentIndex].id
		}

		SettingsList {
			id: results
			visible: !!root.query
			Layout.fillWidth: true
			Layout.fillHeight: true
			catalog: root.catalog
			theme: root.theme.style
			expandAll: true
			groups: root.query ? root.catalog.search(root.query) : []
			onSaved: success => root.noteSave(success)

			UI.Text {
				visible: results.groups.length === 0
				width: results.width
				horizontalAlignment: Text.AlignHCenter
				wrapMode: Text.Wrap
				text: Config.speak(qsTr("No settings match “%1”. Settings of a single widget are on the widget itself.")).arg(root.query)
				textFormat: Text.PlainText
				theme: root.theme.style
			}
		}

		// These come and go while a color is dragged, so they are where they don't move the picker.
		Banner {
			visible: root.theme.plain
			text: qsTr("Some of your colors are hard to read, so this window shows plain ones instead. The rest of the shell uses the colors you chose.")
		}

		Banner {
			id: undoBanner
			visible: root.undo !== null
			text: qsTr("%1 is back to its defaults.").arg(root.undo?.label ?? "")
			action: qsTr("Undo")
			onTriggered: {
				root.noteSave(Config.setAll(root.undo.values))
				root.undo = null
				root.focusSearch()
			}
		}
	}

	Component {
		id: sectionList

		SettingsList {
			id: list
			property string sectionId
			readonly property var section: root.catalog.sections.find(section => section.id === sectionId) ?? null
			catalog: root.catalog
			theme: root.theme.style
			groups: section?.groups ?? []
			onSaved: success => {
				root.noteSave(success)
				root.undo = null
			}

			footer: RowLayout {
				readonly property var chosen: root.chosenPaths(list.section)
				spacing: root.theme.style.panel.margins

				Item { Layout.fillWidth: true }

				PanelButton {
					theme: root.theme.style
					visible: parent.chosen.length > 0
					text: qsTr("Reset all of %1").arg(list.section?.label ?? "")
					onClicked: {
						const fromKeyboard = visualFocus
						root.resetSection(list.section)
						// This button is hidden now.
						if (fromKeyboard) undoBanner.focusAction()
					}
				}
			}
		}
	}
}
