import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import qs
import qs.component as UI

// A scrolling list of groups of settings, as SettingsCatalog describes them.
Flickable {
	id: root

	required property SettingsCatalog catalog
	required property var theme
	property var groups: []
	// Show every group open, as in search results.
	property bool expandAll: false
	// Shown after the last group.
	property Component footer
	signal saved(bool success)

	// The setting whose color picker is open.
	property string _openPicker: ""
	property var _openGroups: ({})

	clip: true
	contentWidth: width
	contentHeight: content.implicitHeight + theme.panel.margins
	boundsBehavior: Flickable.StopAtBounds
	QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: root.theme.primaryFg }

	// Keeps the focused control in view while moving through the list with the keyboard.
	readonly property Item _focused: Window.activeFocusItem
	on_FocusedChanged: Qt.callLater(reveal)

	function reveal() {
		if (!_focused || !root.visible) return
		let item = _focused
		while (item && item !== content) item = item.parent
		if (!item) return
		const margin = 24
		const top = _focused.mapToItem(content, 0, 0).y
		const bottom = top + Math.min(_focused.height, height - 2 * margin)
		if (top - margin < contentY) contentY = Math.max(0, top - margin)
		else if (bottom + margin > contentY + height) contentY = Math.min(Math.max(0, contentHeight - height), bottom + margin - height)
	}

	ColumnLayout {
		id: content
		width: root.width - 12
		spacing: root.theme.panel.margins * 2

		Repeater {
			model: ScriptModel {
				values: root.groups.map((group, index) => index)
			}

			ColumnLayout {
				id: group
				required property int modelData
				readonly property var info: root.groups[modelData] ?? ({ title: "", rows: [] })
				readonly property bool collapsible: !!info.collapsed && !root.expandAll
				readonly property bool open: !collapsible || root._openGroups[modelData] === true
				Layout.fillWidth: true
				spacing: root.theme.panel.margins * 1.5

				QQC.AbstractButton {
					id: heading
					Layout.fillWidth: true
					visible: !!group.info.title
					focusPolicy: group.collapsible ? Qt.StrongFocus : Qt.NoFocus
					hoverEnabled: group.collapsible
					Accessible.role: group.collapsible ? Accessible.Button : Accessible.Heading
					Accessible.name: group.info.title
					Accessible.description: !group.collapsible ? "" : group.open ? qsTr("Expanded") : qsTr("Collapsed")
					onClicked: if (group.collapsible)
						root._openGroups = Object.assign({}, root._openGroups, { [group.modelData]: !group.open })
					Keys.onReturnPressed: click()

					contentItem: RowLayout {
						spacing: root.theme.panel.margins

						UI.Text {
							visible: group.collapsible
							text: "▸"
							theme: root.theme
							rotation: group.open ? 90 : 0
						}

						UI.Text {
							Layout.fillWidth: true
							horizontalAlignment: Text.AlignLeft
							uiText: group.info.title ?? ""
							theme: root.theme
							font.bold: true
							wrapMode: Text.Wrap
						}

						UI.Text {
							readonly property int count: group.info.rows.filter(row =>
								(row.paths ?? [row.path]).some(path => Config.isChosen(path))).length
							visible: group.collapsible && count > 0
							uiText: qsTr("%1 changed").arg(count)
							color: root.theme.accentFg
						}
					}

					background: Rectangle {
						radius: root.theme.button.radius
						color: heading.hovered ? root.theme.button.hoverBg : group.collapsible ? root.theme.button.bg : "transparent"
						border.color: root.theme.glass.borderHover
						border.width: heading.visualFocus ? 1 : 0
					}
					padding: group.collapsible ? root.theme.panel.margins : 0
				}

				UI.Text {
					Layout.fillWidth: true
					visible: !!group.info.note && group.open
					horizontalAlignment: Text.AlignLeft
					uiText: group.info.note ?? ""
					wrapMode: Text.Wrap
					opacity: 0.85
					theme: root.theme
				}

				Repeater {
					model: ScriptModel {
						values: group.open ? group.info.rows.map(row => row.id) : []
					}

					SettingRow {
						required property string modelData
						settingId: modelData
						catalog: root.catalog
						theme: root.theme
						availableWidth: content.width - Layout.leftMargin
						Layout.fillWidth: true
						Layout.leftMargin: root.theme.panel.margins
						expanded: root._openPicker === modelData
						onExpandRequested: root._openPicker = expanded ? "" : modelData
						onSaved: success => root.saved(success)
					}
				}
			}
		}

		Loader {
			Layout.fillWidth: true
			visible: active
			active: !!root.footer
			sourceComponent: root.footer
		}
	}
}
