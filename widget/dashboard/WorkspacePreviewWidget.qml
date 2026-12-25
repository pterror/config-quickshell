import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.component as UI
import qs.io
import qs.widget
import qs

UI.DashboardWidget {
	id: root
	implicitWidth: 320
	preferredContentHeight: edgeToEdge
		? Math.max(1, width * workspaces[0].height / Math.max(1, workspaces[0].width) - cardChromeHeight)
		: gridHeight
	minimumContentHeight: editing ? workspaceEditor.implicitHeight + 2 * contentMargins
		: Math.min(preferredContentHeight, 100)
	customizeText: true
	edgeToEdge: root.single && !root.editing
	contentMargins: edgeToEdge ? 0 : Config._.style.panel.margins

	property int gridHeight: 220
	property bool liveByDefault: Config._.liveWorkspacePreviews
	property bool activateWindows: true
	property bool editing: false
	readonly property bool workspaceLive: (settings.live ?? liveByDefault) === true
	readonly property var selected: {
		if (Array.isArray(settings.workspaces)) return [...new Set(settings.workspaces.map(String))]
		const legacy = String(settings.workspaces ?? "").split(",").map(value => value.trim()).filter(Boolean)
		return legacy.length ? [...new Set(legacy)] : null
	}
	readonly property var availableWorkspaces: WindowIndex.recomputeWorkspaces(true)
	readonly property var defaultWorkspaces: availableWorkspaces.filter(workspace => settings.showSpecial === true || !workspace.special)
	readonly property var workspaces: selected === null ? defaultWorkspaces : selected.map(resolveWorkspace).filter(Boolean)
	readonly property bool single: workspaces.length === 1
	readonly property var selectionNames: selected === null ? defaultWorkspaces.map(workspace => workspace.name)
		: [...new Set(selected.map(key => resolveWorkspace(key)?.name ?? key))]
	readonly property var workspaceChoices: [...new Set(availableWorkspaces.map(workspace => workspace.name).concat(selected ?? []))]

	function resolveWorkspace(key) {
		const workspace = availableWorkspaces.find(value => value.name === key)
			?? availableWorkspaces.find(value => value.number >= 0 && String(value.number) === key)
			?? availableWorkspaces.find(value => String(value.id) === key)
		if (workspace) return workspace
		const id = Number(key)
		if ((!Compositor.isHyprland && !Compositor.isI3) || !/^[1-9]\d*$/.test(key) || id > 2147483647) return null
		return {
			id,
			name: key,
			width: Config.screens.primary?.width ?? 1920,
			height: Config.screens.primary?.height ?? 1080,
			clients: [],
			special: false,
		}
	}

	function save(changes) {
		Config.updateWidgetInstance(instanceId, { settings: Object.assign({}, settings, changes) })
	}

	function toggleWorkspace(name) {
		const names = selectionNames
		save({ workspaces: names.includes(name) ? names.filter(value => value !== name) : names.concat([name]) })
	}

	function addWorkspace(key) {
		const workspace = resolveWorkspace(key.trim())
		if (!workspace) return false
		const names = selectionNames
		if (!names.includes(workspace.name)) save({ workspaces: names.concat([workspace.name]) })
		return true
	}

	onVisibleChanged: if (visible) WindowIndex.refetchClients()
	Component.onCompleted: if (visible) WindowIndex.refetchClients()

	headerAction: Component {
		UI.HoverIcon {
			source: Config.iconUrl(root.editing ? "flat/close.svg" : "flat/add.svg")
			maxSize: 14
			toolTip: root.editing ? qsTr("Done choosing workspaces") : qsTr("Choose workspaces")
			Accessible.name: toolTip
			onClicked: root.editing = !root.editing
		}
	}

	UI.Text {
		anchors.centerIn: parent
		visible: !root.editing && !root.workspaces.length
		text: root.selected === null ? qsTr("No workspaces available") : qsTr("Choose workspaces with +")
		font.pointSize: root.configuredTextSize()
		color: root.configuredColor("textColor", Config._.style.widget.fg)
	}

	QQC.ScrollView {
		id: scroll
		anchors.fill: parent
		visible: !root.editing && root.workspaces.length > 0
		contentWidth: availableWidth
		contentHeight: root.single ? availableHeight : previews.implicitHeight
		QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff
		QQC.ScrollBar.vertical.policy: root.single ? QQC.ScrollBar.AlwaysOff : QQC.ScrollBar.AsNeeded
		clip: true

		GridLayout {
			id: previews
			width: scroll.availableWidth
			height: root.single ? scroll.availableHeight : implicitHeight
			columns: Math.max(1, Math.min(root.workspaces.length, Math.floor(width / 150)))
			columnSpacing: root.single ? 0 : Config._.style.widget.margins
			rowSpacing: columnSpacing

			Repeater {
				model: root.editing ? [] : root.workspaces

				ColumnLayout {
					id: tile
					required property var modelData
					readonly property bool current: modelData.name === Compositor.focusedWorkspace?.name
					readonly property real scrollY: scroll.contentItem.contentY ?? 0
					readonly property bool onScreen: y + height > scrollY && y < scrollY + scroll.availableHeight
					Layout.fillWidth: true
					Layout.fillHeight: root.single
					Layout.preferredWidth: Math.max(1, (previews.width - (previews.columns - 1) * previews.columnSpacing) / previews.columns)
					spacing: root.single ? 0 : Config._.style.widget.margins

					UI.Text {
						visible: !root.single
						Layout.fillWidth: true
						text: tile.modelData.name ?? String(tile.modelData.id)
						textFormat: Text.PlainText
						elide: Text.ElideRight
						font.pointSize: root.configuredTextSize()
						font.bold: tile.current
						color: root.configuredColor("textColor", tile.current ? Config._.style.accentFg : Config._.style.widget.fg)
					}

					Item {
						Layout.fillWidth: true
						Layout.fillHeight: root.single
						Layout.preferredHeight: root.single ? scroll.availableHeight
							: tile.width * tile.modelData.height / Math.max(1, tile.modelData.width)

						WorkspaceOverview {
							id: preview
							anchors.fill: parent
							workspaceId: tile.modelData.id
							workspaceName: tile.modelData.name ?? ""
							workspaceWidth: tile.modelData.width
							workspaceHeight: tile.modelData.height
							clients: tile.modelData.clients
							special: tile.modelData.special ?? false
							livePreviews: root.workspaceLive
							captureEnabled: root.visible && tile.onScreen
							fitHeight: root.single
							framed: !root.single
							highlighted: tile.current
							showLabel: false
							closeOverviewOnActivate: false
							activateWindows: root.activateWindows
						}

						HoverHandler { id: tileHover }

						RowLayout {
							anchors.top: parent.top
							anchors.right: parent.right
							anchors.margins: Config._.style.widget.margins
							visible: root.managed && !root.single && (tileHover.hovered || onlyHere.activeFocus || remove.activeFocus)

							UI.PanelButton {
								id: onlyHere
								text: qsTr("Only this")
								Accessible.name: qsTr("Show only workspace %1").arg(preview.workspaceName)
								onClicked: root.save({ workspaces: [preview.workspaceName || String(preview.workspaceId)] })
							}

							UI.HoverIcon {
								id: remove
								Layout.preferredWidth: size
								Layout.preferredHeight: size
								source: Config.iconUrl("flat/close.svg")
								maxSize: 14
								toolTip: qsTr("Remove workspace %1").arg(preview.workspaceName)
								Accessible.name: toolTip
								onClicked: root.toggleWorkspace(preview.workspaceName)
							}
						}
					}
				}
			}
		}
	}

	ColumnLayout {
		id: workspaceEditor
		anchors.fill: parent
		Keys.onEscapePressed: root.editing = false
		visible: root.editing

		RowLayout {
			Layout.fillWidth: true

			UI.PanelButton {
				text: qsTr("All workspaces")
				enabled: root.selected !== null
				onClicked: root.save({ workspaces: null })
			}

			Item { Layout.fillWidth: true }

			UI.Text { text: qsTr("Live") }

			UI.Switch {
				checkable: false
				checked: root.workspaceLive
				Accessible.name: qsTr("Live workspace previews")
				onClicked: root.save({ live: !root.workspaceLive })
			}
		}

		RowLayout {
			Layout.fillWidth: true

			UI.LauncherField {
				id: workspaceInput
				Layout.fillWidth: true
				placeholderText: qsTr("Workspace name or number")
				Accessible.name: placeholderText

				function add() {
					if (root.addWorkspace(text)) clear()
				}

				onAccepted: add()
			}

			UI.PanelButton {
				text: qsTr("Add")
				enabled: !!root.resolveWorkspace(workspaceInput.text.trim())
				onClicked: workspaceInput.add()
			}
		}

		QQC.ScrollView {
			id: choiceScroll
			Layout.fillWidth: true
			Layout.fillHeight: true
			Layout.minimumHeight: workspaceInput.implicitHeight
			contentWidth: availableWidth
			contentHeight: choices.implicitHeight
			QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff
			clip: true

			Flow {
				id: choices
				width: choiceScroll.availableWidth
				spacing: Config._.style.widget.margins

				Repeater {
					model: root.editing ? root.workspaceChoices : []

					UI.PanelButton {
						required property string modelData
						readonly property bool selected: root.selectionNames.includes(modelData)
						text: (selected ? "✓ " : "+ ") + modelData
						Accessible.name: selected ? qsTr("Remove workspace %1").arg(modelData)
							: qsTr("Add workspace %1").arg(modelData)
						onClicked: root.toggleWorkspace(modelData)
					}
				}
			}
		}
	}
}
