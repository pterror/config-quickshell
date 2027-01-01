import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.component as UI
import qs.io
import qs.widget
import qs

// Previews of workspaces, which switch to them when clicked: all of them, the chosen ones, or the
// current one.
UI.DashboardWidget {
	id: root
	implicitWidth: defaults.width
	preferredContentHeight: edgeToEdge
		? Math.max(1, width / savedScale * workspaces[0].height / Math.max(1, workspaces[0].width))
		: defaults.height
	minimumContentHeight: choosing ? workspaceEditor.implicitHeight + 2 * contentMargins
		: Math.min(preferredContentHeight, 100)
	customizeText: true
	edgeToEdge: root.single && !root.choosing
	contentMargins: edgeToEdge ? 0 : Config._.style.panel.margins

	property bool choosing: false
	readonly property var defaults: Config.widgetDefaultGeometry(widgetType)
	readonly property bool workspaceLive: (settings.live ?? Config._.liveWorkspacePreviews) === true
	readonly property bool currentOnly: settings.currentOnly === true
	readonly property var selected: {
		if (Array.isArray(settings.workspaces)) return [...new Set(settings.workspaces.map(String))]
		const legacy = String(settings.workspaces ?? "").split(",").map(value => value.trim()).filter(Boolean)
		return legacy.length ? [...new Set(legacy)] : null
	}
	readonly property var availableWorkspaces: WindowIndex.recomputeWorkspaces(true)
	readonly property var defaultWorkspaces: availableWorkspaces.filter(workspace => settings.showSpecial === true || !workspace.special)
	readonly property var workspaces: currentOnly ? [resolveWorkspace(Compositor.focusedWorkspace?.name)].filter(Boolean)
		: selected === null ? defaultWorkspaces : selected.map(resolveWorkspace).filter(Boolean)
	readonly property real tileSpacing: single ? 0 : Config._.style.widget.margins
	readonly property bool single: workspaces.length === 1
	readonly property var selectionNames: currentOnly ? [] : selected === null ? defaultWorkspaces.map(workspace => workspace.name)
		: [...new Set(selected.map(key => resolveWorkspace(key)?.name ?? key))]
	readonly property var workspaceChoices: [...new Set(availableWorkspaces.map(workspace => workspace.name).concat(selected ?? []))]

	function resolveWorkspace(key) {
		const workspace = availableWorkspaces.find(value => value.name === key)
			?? availableWorkspaces.find(value => value.number >= 0 && String(value.number) === key)
			?? (Compositor.isHyprland ? availableWorkspaces.find(value => String(value.id) === key) : null)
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

	function choose(names) { saveSettings({ workspaces: names, currentOnly: undefined }) }

	function toggleWorkspace(name) {
		const names = selectionNames
		choose(names.includes(name) ? names.filter(value => value !== name) : names.concat([name]))
	}

	function addWorkspace(key) {
		const workspace = resolveWorkspace(key.trim())
		if (!workspace) return false
		const names = selectionNames
		if (!names.includes(workspace.name)) choose(names.concat([workspace.name]))
		return true
	}

	function revealCurrent() {
		const tile = previews.children.find(item => item.current === true)
		if (!tile) return
		const flickable = scroll.contentItem
		flickable.contentY = Math.max(tile.y + tile.height - scroll.availableHeight, Math.min(tile.y, flickable.contentY))
	}

	FontMetrics {
		id: nameMetrics
		font.family: Config._.font.family
		font.pointSize: root.partSize("names", root.configuredTextSize())
	}

	onVisibleChanged: if (visible) WindowIndex.refetchClients()
	Component.onCompleted: if (visible) WindowIndex.refetchClients()

	headerAction: Component {
		UI.HoverIcon {
			source: Config.iconUrl(root.choosing ? "flat/close.svg" : "flat/add.svg")
			maxSize: 14
			toolTip: Config.speak(root.choosing ? qsTr("Done choosing workspaces") : qsTr("Choose workspaces"))
			Accessible.name: toolTip
			onClicked: root.choosing = !root.choosing
		}
	}

	UI.WidgetText {
		widget: root
		widgetPart: "message"
		anchors.centerIn: parent
		visible: !root.choosing && !root.workspaces.length
		uiText: root.currentOnly || root.selected === null ? qsTr("No workspaces available") : qsTr("Choose workspaces with +")
	}

	QQC.ScrollView {
		id: scroll
		anchors.fill: parent
		visible: !root.choosing && root.workspaces.length > 0
		contentWidth: availableWidth
		contentHeight: root.single ? availableHeight : previews.implicitHeight
		QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff
		QQC.ScrollBar.vertical.policy: root.single ? QQC.ScrollBar.AlwaysOff : QQC.ScrollBar.AsNeeded
		clip: true

		GridLayout {
			id: previews
			width: scroll.availableWidth
			height: root.single ? scroll.availableHeight : implicitHeight
			// The largest previews that all fit, or small ones that scroll.
			columns: {
				const count = root.workspaces.length
				const most = Math.max(1, Math.min(count, Math.floor((width + columnSpacing) / (80 + columnSpacing))))
				const ratio = Math.max(...root.workspaces.map(workspace => workspace.height / Math.max(1, workspace.width)))
				for (let columns = 1; columns < most; ++columns) {
					const tileHeight = nameMetrics.height + root.tileSpacing
						+ ratio * (width - (columns - 1) * columnSpacing) / columns
					const rows = Math.ceil(count / columns)
					if (rows * tileHeight + (rows - 1) * rowSpacing <= scroll.availableHeight) return columns
				}
				return most
			}
			columnSpacing: root.single ? 0 : Config._.style.widget.margins
			rowSpacing: columnSpacing
			onHeightChanged: Qt.callLater(root.revealCurrent)

			Repeater {
				model: root.choosing ? [] : root.workspaces

				ColumnLayout {
					id: tile
					required property var modelData
					readonly property bool current: modelData.name === Compositor.focusedWorkspace?.name
					readonly property real scrollY: scroll.contentItem.contentY ?? 0
					readonly property bool onScreen: y + height > scrollY && y < scrollY + scroll.availableHeight
					Layout.fillWidth: true
					Layout.fillHeight: root.single
					Layout.preferredWidth: Math.max(1, (previews.width - (previews.columns - 1) * previews.columnSpacing) / previews.columns)
					spacing: root.tileSpacing
					onCurrentChanged: if (current) Qt.callLater(root.revealCurrent)

					UI.WidgetText {
						widget: root
						widgetPart: "names"
						defaultColor: tile.current ? Config._.style.accentFg : Config._.style.widget.fg
						visible: !root.single
						Layout.fillWidth: true
						text: tile.modelData.name ?? String(tile.modelData.id)
						textFormat: Text.PlainText
						elide: Text.ElideRight
						font.bold: tile.current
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
							showLabel: root.single
							widget: root
							closeOverviewOnActivate: false
						}

						HoverHandler { id: tileHover }

						RowLayout {
							anchors.top: parent.top
							anchors.right: parent.right
							anchors.margins: Config._.style.widget.margins
							// They would cover a small preview.
							visible: root.managed && !root.single && 2 * implicitWidth < parent.width && (tileHover.hovered || onlyHere.activeFocus || remove.activeFocus)

							UI.PanelButton {
								id: onlyHere
								text: qsTr("Only this")
								Accessible.name: qsTr("Show only workspace %1").arg(preview.workspaceName)
								onClicked: root.choose([preview.workspaceName || String(preview.workspaceId)])
							}

							UI.HoverIcon {
								id: remove
								Layout.preferredWidth: size
								Layout.preferredHeight: size
								source: Config.iconUrl("flat/close.svg")
								maxSize: 14
								toolTip: Config.speak(qsTr("Remove workspace %1")).arg(preview.workspaceName)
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
		Keys.onEscapePressed: root.choosing = false
		visible: root.choosing

		RowLayout {
			Layout.fillWidth: true

			UI.PanelButton {
				text: qsTr("All workspaces")
				enabled: root.currentOnly || root.selected !== null
				onClicked: root.choose(null)
			}

			UI.PanelButton {
				text: qsTr("Current one")
				Accessible.name: qsTr("Show only the current workspace")
				enabled: !root.currentOnly
				onClicked: root.saveSettings({ currentOnly: true })
			}

			Item { Layout.fillWidth: true }

			UI.Text { uiText: qsTr("Live") }

			UI.Switch {
				checkable: false
				checked: root.workspaceLive
				Accessible.name: qsTr("Live workspace previews")
				onClicked: root.saveSettings({ live: !root.workspaceLive })
			}
		}

		RowLayout {
			Layout.fillWidth: true

			UI.LauncherField {
				id: workspaceInput
				Layout.fillWidth: true
				placeholderText: Config.speak(qsTr("Workspace name or number"))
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
					model: root.choosing ? root.workspaceChoices : []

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
