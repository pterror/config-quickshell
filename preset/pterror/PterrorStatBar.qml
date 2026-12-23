import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.io
import qs.component
import qs.widget
import qs

// Frosted-glass top bar: translucent tint + hairline border (config/ConfigBase.qml
// `style.glass`). No backdrop blur (deliberately not used). Flush against the
// screen's top/left/right edges, so there's also no surface headroom for a drop
// shadow here.

PanelWindow {
	id: root
	property string activeWindowTitle: ""
	readonly property var compositor: Config.services.compositor
	anchors { left: true; right: true; top: true }
	implicitHeight: 32 // TODO[broken]: Config._.style.hBar.height
	color: "transparent"
	Component.onCompleted: {
		activeWindowTitle = compositor?.activeWindow?.title ?? ""
		if (this.WlrLayershell) {
			this.WlrLayershell.layer = WlrLayer.Bottom
			this.WlrLayershell.namespace = "shell:bar"
		}
	}

	Connections {
		target: root.compositor?.activeToplevel ?? root.compositor?.activeWindow ?? null
		function onTitleChanged() {
			root.activeWindowTitle = root.compositor?.activeToplevel?.title
				?? root.compositor?.activeWindow?.title
				?? ""
		}
	}

	Connections {
		target: root.compositor ?? null
		function onActiveToplevelChanged() {
			root.activeWindowTitle = root.compositor?.activeToplevel?.title
				?? root.compositor?.activeWindow?.title
				?? ""
		}
	}

	Rectangle {
		id: barRect
		anchors.fill: parent
		color: Config._.style.bar.bg
		radius: Config._.style.hBar.radius
		border.color: Config._.style.bar.outline
		border.width: Config._.style.hBar.border

		RowLayout {
			height: parent.height
			anchors.left: parent.left
			anchors.leftMargin: Config._.style.hBar.margins
			anchors.verticalCenter: parent.verticalCenter

			TextMetrics {
				id: clockMetrics
				font: clock.font
				text: " 88:88:88 88/88"
			}

			Text {
				id: clock
				Layout.preferredWidth: Math.ceil(clockMetrics.advanceWidth)
				function n(n) { return String(n).padStart(2, "0") }
				text: " " + n(Time.time.getHours()) + ":" + n(Time.time.getMinutes()) + ":" + n(Time.time.getSeconds()) + " " + n(Time.time.getDate()) + "/" + n(Time.time.getMonth() + 1)
			}

			PanelButton {
				visible: !Compositor.isHyprland
				text: qsTr("Search")
				onClicked: Shortcuts.launcherVisible = !Shortcuts.launcherVisible
			}
		}

		RowLayout {
			height: parent.height
			anchors.centerIn: parent

			Text {
				text: root.activeWindowTitle.normalize("NFKC").toLowerCase()
			}
		}

		RowLayout {
			height: parent.height
			anchors.right: parent.right
			anchors.rightMargin: Config._.style.hBar.margins
			anchors.verticalCenter: parent.verticalCenter

			TrayStatus { anchorWindow: root; anchorItem: barRect; extraGrabWindows: [root] }

			HoverItem {
				visible: Compositor.isHyprland || Compositor.isI3
				onClicked: Config._.workspacesOverview.visible = !Config._.workspacesOverview.visible
				Row {
					id: workspaceRow
					spacing: 5

					readonly property real expansionScale: {
						let expansion = 0
						let budget = 0
						for (const dot of children) {
							if (dot.visible && dot.animatedExpansion !== undefined) {
								expansion += dot.animatedExpansion
								budget = dot.expandedWidthDelta
							}
						}
						// Share one wide dot's extra width across the in-flight animations.
						return expansion > 0 ? budget / expansion : 1
					}

					Repeater {
						model: HyprlandWorkspacesModel { count: 9 }
						WorkspaceExpandingDot { expansionScale: workspaceRow.expansionScale }
					}
				}
			}
		}
	}
}
