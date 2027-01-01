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
	anchors { left: true; right: true; top: true }
	implicitHeight: 32 // TODO[broken]: Config._.style.hBar.height
	color: "transparent"
	Component.onCompleted: {
		if (this.WlrLayershell) {
			this.WlrLayershell.layer = WlrLayer.Bottom
			this.WlrLayershell.namespace = "shell:bar"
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
			id: leftRow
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
				visible: Config._.launcher.barButton
				text: qsTr("Search")
				onClicked: Shortcuts.launcherVisible = !Shortcuts.launcherVisible
			}
		}

		// In the middle of the screen, unless it's too long to fit there.
		ActiveWindowTitle {
			readonly property real start: leftRow.x + leftRow.width + Config._.style.panel.margins
			readonly property real end: rightRow.x - Config._.style.panel.margins
			lowercase: true
			anchors.verticalCenter: parent.verticalCenter
			width: Math.max(0, Math.min(Math.ceil(implicitWidth), end - start))
			x: Math.max(start, Math.min(Math.round((parent.width - width) / 2), end - width))
		}

		RowLayout {
			id: rightRow
			height: parent.height
			anchors.right: parent.right
			anchors.rightMargin: Config._.style.hBar.margins
			anchors.verticalCenter: parent.verticalCenter

			TrayStatus { anchorWindow: root; anchorItem: barRect; extraGrabWindows: [root] }

			HoverIcon {
				visible: Config._.bar.settingsButton
				source: Config.iconUrl("flat/settings.svg")
				size: Config._.style.trayStatus.iconSize
				Accessible.name: qsTr("Settings")
				onClicked: SettingsControl.toggle("general")
			}

			HoverItem {
				visible: Compositor.isHyprland || Compositor.isI3
				toolTip: Compositor.focusedWorkspace ? Config.speak(qsTr("Workspace %1")).arg(Compositor.focusedWorkspace.name) : ""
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
						model: HyprlandWorkspacesModel { count: Config._.workspaceCount }
						WorkspaceExpandingDot { expansionScale: workspaceRow.expansionScale }
					}
				}
			}
		}
	}
}
