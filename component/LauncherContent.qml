import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import qs
import qs.io
import qs.io.search

ColumnLayout {
	id: root
	signal dismissed()
	property bool settingsOpen: false
	property bool collapseEmptyResults: false
	property bool focusOnOpen: false
	readonly property bool expanded: settingsOpen || !collapseEmptyResults || query.text.trim().length > 0
	spacing: theme.panel.margins

	readonly property var results: {
		if (!expanded) return []
		const card = search.weather.result ?? search.stocks.result ?? search.currency.result
		return card ? [card] : search.search(query.text)
	}
	readonly property var resultRows: {
		const byKey = new Map()
		const keys = []
		for (const result of results) {
			const base = result.key ?? JSON.stringify([result.source, result.title, result.subtitle, result.icon])
			let key = base
			for (let occurrence = 2; byKey.has(key); ++occurrence) key = base + "#" + occurrence
			byKey.set(key, result)
			keys.push(key)
		}
		return { byKey, keys }
	}

	readonly property var theme: Config._.style
	readonly property var style: theme.widget

	Search {
		id: search
		files.query: !root.settingsOpen && settings.files && !weather.match && !stocks.ticker
			&& !currency.conversion && scopedProviders(query.text).length === 0 ? query.text : ""
		currency.query: !root.settingsOpen && settings.currencyConversions ? query.text : ""
		weather.query: !root.settingsOpen && settings.weather ? query.text : ""
		stocks.query: !root.settingsOpen && settings.stockLinks ? query.text : ""
	}

	function run(index: int) {
		const result = results[index]
		if (!result?.execute) return
		result.execute()
		if (result.keepOpen) return
		query.clear()
		dismissed()
	}

	function resetSelection() {
		list.currentIndex = list.count ? 0 : -1
		list.positionViewAtBeginning()
	}

	function moveSelection(direction: int) {
		if (list.count === 0) return
		list.currentIndex = (list.currentIndex + direction + list.count) % list.count
		list.positionViewAtIndex(list.currentIndex, ListView.Contain)
	}

	// Also types `text` at the end.
	function focusSearch(text: string) {
		if (settingsOpen) closeSettings()
		query.forceActiveFocus()
		if (text) query.insert(query.length, text)
	}

	Component.onCompleted: {
		if (focusOnOpen) query.forceActiveFocus()
		WindowIndex.refetchClients()
	}
	function openSettings() {
		settingsOpen = true
		settingsButton.forceActiveFocus()
	}

	function closeSettings() {
		settingsLoader.item?.save()
		settingsOpen = false
		query.forceActiveFocus()
	}

	Shortcut {
		sequence: "Ctrl+,"
		enabled: root.visible
		onActivated: {
			if (root.settingsOpen) root.closeSettings()
			else root.openSettings()
		}
	}

	RowLayout {
		Layout.fillWidth: true
		spacing: root.style.margins
		LauncherField {
			id: query
			visible: !root.settingsOpen
			Layout.fillWidth: true
			focus: root.focusOnOpen
			placeholderText: qsTr("Search")

			onTextChanged: Qt.callLater(root.resetSelection)
			onAccepted: root.run(list.currentIndex)
			Keys.onUpPressed: root.moveSelection(-1)
			Keys.onDownPressed: root.moveSelection(1)
			// With nothing left to undo here, undo what was last done to a widget.
			Keys.onPressed: event => {
				const redo = event.matches(StandardKey.Redo) || event.key === Qt.Key_Y && event.modifiers === Qt.ControlModifier
				if (redo && !canRedo) event.accepted = Config.widgetHistory.redo()
				else if (event.matches(StandardKey.Undo) && !canUndo) event.accepted = Config.widgetHistory.undo()
			}
			Keys.onEscapePressed: {
				clear()
				root.dismissed()
			}
		}

		Text {
			Layout.fillWidth: true
			Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
			visible: root.settingsOpen
			text: qsTr("Launcher settings")
			font.family: Config._.font.family
			font.pointSize: root.style.fontSize
			color: root.style.fg
		}

		HoverIcon {
			id: settingsButton
			source: Config.iconUrl(root.settingsOpen ? "flat/close.svg" : "flat/settings.svg")
			size: query.implicitHeight
			maxSize: Config._.style.iconButton.size
			Layout.preferredWidth: size
			Layout.preferredHeight: size
			toolTip: root.settingsOpen ? qsTr("Close settings") : qsTr("Settings (Ctrl+,)")
			Accessible.name: root.settingsOpen ? qsTr("Close launcher settings") : qsTr("Launcher settings")
			onClicked: {
				if (root.settingsOpen) root.closeSettings()
				else root.openSettings()
			}
			Keys.onEscapePressed: if (root.settingsOpen) root.closeSettings()
		}
	}

	Loader {
		id: settingsLoader
		Layout.fillWidth: true
		Layout.fillHeight: true
		active: root.settingsOpen
		visible: active
		sourceComponent: LauncherSettings {}
		onLoaded: if (!Config._.reducedMotion) settingsFade.restart()
		Keys.onEscapePressed: root.closeSettings()

		NumberAnimation on opacity {
			id: settingsFade
			running: false
			from: 0
			to: 1
			duration: root.theme.button.animationDuration
			easing.type: Easing.OutCubic
		}
	}

	ListView {
		id: list
		visible: root.expanded && !root.settingsOpen
		Layout.fillWidth: true
		Layout.fillHeight: true
		clip: true
		spacing: root.style.margins / 2
		model: ScriptModel { values: root.resultRows.keys }
		onCountChanged: {
			if (count > 0 && currentIndex < 0) currentIndex = 0
		}
		boundsBehavior: Flickable.StopAtBounds
		QQC.ScrollBar.vertical: QQC.ScrollBar {
			palette.mid: root.theme.primaryFg
		}

		Text {
			anchors.centerIn: parent
			visible: list.count === 0
			text: query.text.trim() ? qsTr("No results") : qsTr("No applications found")
			color: root.theme.primaryFg
			font.family: Config._.font.family
		}

		delegate: Rectangle {
			id: row
			required property int index
			required property string modelData
			readonly property var result: root.resultRows.byKey.get(modelData) ?? ({})
			width: ListView.view.width - 10
			height: Math.max(36, labels.implicitHeight + 2 * root.style.margins)
			radius: root.style.radius
			color: ListView.isCurrentItem ? root.theme.highlightBg : pointer.containsMouse ? root.style.hoverBg : "transparent"

			RowLayout {
				anchors.fill: parent
				anchors.leftMargin: root.theme.panel.margins
				anchors.rightMargin: root.theme.panel.margins
				spacing: root.theme.panel.margins

				Image {
					id: resultIcon
					Layout.preferredWidth: root.theme.icon.size * 0.75
					Layout.preferredHeight: Layout.preferredWidth
					fillMode: Image.PreserveAspectFit
					asynchronous: true

					property string resolvedIcon: ""
					source: resolvedIcon || row.result.iconUrl || ""

					function loadIcon() {
						const key = row.modelData
						resolvedIcon = ""
						const result = row.result
						if (!result.iconUrl && result.loadIcon) {
							result.loadIcon().then(url => {
								if (row?.modelData === key && url) resultIcon.resolvedIcon = url
							})
						}
					}

					Component.onCompleted: loadIcon()
					Connections {
						target: row
						function onModelDataChanged() { resultIcon.loadIcon() }
					}

					Image {
						anchors.fill: parent
						asynchronous: true
						fillMode: Image.PreserveAspectFit
						visible: resultIcon.status !== Image.Ready
						source: visible ? Quickshell.iconPath(row.result.icon || "application-x-executable", true) : ""
					}
				}

				ColumnLayout {
					id: labels
					Layout.fillWidth: true
					spacing: 0

					Text {
						Layout.fillWidth: true
						text: row.result.title ?? ""
						textFormat: Text.PlainText
						color: root.style.fg
						elide: Text.ElideRight
						font.family: Config._.font.family
						font.pointSize: root.style.fontSize
					}

					Text {
						Layout.fillWidth: true
						visible: text.length > 0 && query.text.trim().length > 0
						text: row.result.subtitle ?? ""
						textFormat: Text.PlainText
						color: root.theme.primaryFg
						opacity: 0.8
						elide: Text.ElideRight
						font.family: Config._.font.family
						font.pointSize: root.style.fontSize - 2
					}
				}

				Text {
					visible: query.text.trim().length > 0
					text: row.result.source ?? ""
						textFormat: Text.PlainText
					color: root.theme.primaryFg
					font.family: Config._.font.family
					font.pointSize: root.style.fontSize - 2
				}
			}

			MouseArea {
				id: pointer
				anchors.fill: parent
				hoverEnabled: true
				cursorShape: row.result.execute ? Qt.PointingHandCursor : Qt.ArrowCursor
				onClicked: root.run(row.index)
			}
		}
	}
}
