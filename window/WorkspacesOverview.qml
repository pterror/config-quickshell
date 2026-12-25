import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import qs.io
import qs.component
import qs.widget
import qs

LazyLoader {
	id: root
	property list<var> extraGrabWindows: []
	property int maxWidth: 384
	property int columns: 3
	property int rows: -1
	property int spacing: 8

	property bool shouldShow: !Config.services.compositor.isOverlaid && Config._.workspacesOverview.visible
	onShouldShowChanged: {
		if (shouldShow) loading = true
		else active = false
	}

	PanelWindow {
		id: window
		screen: Config.services.compositor.focusedScreen
		color: "transparent"
		Component.onCompleted: if (window.WlrLayershell) window.WlrLayershell.namespace = "shell:workspaces"
		property list<var> workspacesData: []
		property list<var> workspaces: WindowIndex.recomputeWorkspaces(Config._.workspacesOverview.showSpecial)
		implicitWidth: content.implicitWidth
		implicitHeight: content.implicitHeight
		focusable: !Compositor.isHyprland
		onVisibleChanged: {
			if (!visible) return
			if (!Compositor.isHyprland) content.forceActiveFocus()
			WindowIndex.refetchClients()
		}

		// `onVisibleChanged` does not fire on reload
		PersistentProperties { onLoaded: WindowIndex.refetchClients() }

		HyprlandFocusGrab {
			windows: [window].concat(extraGrabWindows)
			active: Compositor.isHyprland && window.visible && Config._.workspacesOverview.visible
			onCleared: if (Compositor.isHyprland) Config._.workspacesOverview.visible = false
		}

		Rectangle {
			id: content
			Keys.onEscapePressed: Config._.workspacesOverview.visible = false
			color: Config._.style.workspacesOverview.bg
			radius: Config._.style.panel.radius
			implicitWidth: grid.implicitWidth + grid.anchors.margins * 2
			implicitHeight: grid.implicitHeight + grid.anchors.margins * 2

			GridLayout {
				id: grid
				anchors.fill: parent
				anchors.margins: window.workspaces.length === 1 ? 0 : Config._.style.panel.margins
				// More workspaces than fit in three rows get more columns.
				columns: Math.max(1, Math.min(Math.max(root.columns, Math.ceil(Math.sqrt(window.workspaces.length))),
					window.workspaces.length))
				rows: root.rows
				columnSpacing: window.workspaces.length === 1 ? 0 : root.spacing
				rowSpacing: columnSpacing

				Repeater {
					model: workspaces

					WorkspaceOverview {
						required property var modelData
						readonly property int rowCount: Math.ceil(window.workspaces.length / grid.columns)
						readonly property real roomForRow: ((window.screen?.height ?? 1080) - 128) / rowCount - root.spacing
						Layout.preferredWidth: Math.min(root.maxWidth, ((window.screen?.width ?? 1920) - 64) / grid.columns - root.spacing,
							roomForRow * workspaceWidth / Math.max(1, workspaceHeight))
						Layout.preferredHeight: width * workspaceHeight / Math.max(1, workspaceWidth)
						livePreviews: Config._.workspacesOverview.livePreviews
						highlighted: modelData.name === Compositor.focusedWorkspace?.name
						workspaceId: modelData.id
						workspaceName: modelData.name ?? ""
						workspaceWidth: modelData.width
						workspaceHeight: modelData.height
						clients: modelData.clients
						special: modelData.special ?? false
					}
				}
			}
		}
	}
}
