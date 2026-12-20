import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../library/Widgets.mjs" as Widgets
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

			Text {
				function n(n) { return String(n).padStart(2, "0") }
				text: " " + n(Time.time.getHours()) + ":" + n(Time.time.getMinutes()) + ":" + n(Time.time.getSeconds()) + " " + n(Time.time.getDate()) + "/" + n(Time.time.getMonth() + 1)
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
				onClicked: {
					if (!visualizerShowcaseLoader.active) visualizerShowcaseLoader.loading = true
					else visualizerShowcaseLoader.active = false
				}

				Text {
					id: visualizerText
					text: "showcase"

					LazyLoader {
						id: visualizerShowcaseLoader
						PopupWindow {
							id: visualizerPopup
							anchor.window: root
							anchor.rect.x: (root.screen.width - visualizerPopup.implicitWidth) / 2
							anchor.rect.y: (root.screen.height - visualizerPopup.implicitHeight) / 2
							extraGrabWindows: [root]
							implicitWidth: Math.min(1600, root.screen.width - 160)
							implicitHeight: Math.min(1100, root.screen.height - 160)
							visible: true
							// Keep the loader's active/loading toggle in sync when
							// HyprlandFocusGrab closes this popup via an outside click
							// (see PopupWindow.dismissed doc comment).
							onDismissed: Qt.callLater(() => visualizerShowcaseLoader.active = false)

							VisualizerShowcaseContent {
								anchors.fill: parent
								onCloseRequested: visualizerShowcaseLoader.active = false
							}
						}
					}
				}
			}

			HoverItem {
				active: Config._.widgets.visible
				onClicked: Widgets.toggleOverlay(Config)

				Text {
					text: "widgets"
				}
			}

			HoverItem {
				onClicked: Widgets.openWidget(Config, "WidgetPaletteWidget", {
					editMode: false,
					reuseExisting: true,
					x: Math.max(16, root.width - 380 - 24),
					y: root.height + 16,
				})

				Text {
					text: "+"
				}
			}

			HoverItem {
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
