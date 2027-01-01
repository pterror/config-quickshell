import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.io
import qs.component
import qs.widget
import qs

// The notifications in NotificationStore.popups, stacked in the top right corner of the focused
// screen. Those that don't fit are reached by scrolling.
Scope {
	id: root

	readonly property var popups: NotificationStore.popups
	readonly property int motionDuration: Config._.reducedMotion ? 0 : Config._.style.button.animationDuration
	// Those that arrive while the session is locked are in the history afterwards.
	readonly property bool shown: popups.length > 0 && !SessionLock.locked

	Component.onCompleted: if (shown) loader.active = true
	onShownChanged: {
		if (shown) {
			fadeOut.stop()
			loader.active = true
		} else {
			fadeOut.restart()
		}
	}

	Timer {
		id: fadeOut
		interval: root.motionDuration
		onTriggered: loader.active = false
	}

	// Created anew each time, because the pointer's last known position would otherwise outlive a
	// hidden window and hold the next popups.
	LazyLoader {
		id: loader

		PanelWindow {
			id: window
			readonly property var layerShell: window.WlrLayershell
			readonly property int margin: Config._.style.panel.margins
			// The popup the user is writing a reply in, or is about to.
			property Item replyPopup: null
			property bool hadFocus: false

			// `screen` isn't bound because a change during a config reload crashes.
			function followFocus() {
				const focused = Compositor.focusedScreen
				if (focused && !NotificationStore.held && window.screen?.name !== focused.name) window.screen = focused
			}

			onReplyPopupChanged: hadFocus = false

			screen: Config.screens.primary
			anchors { top: true; right: true; bottom: true }
			exclusiveZone: 0
			implicitWidth: Config._.style.notification.width + 2 * margin
			color: "transparent"
			mask: Region { item: stack }

			Component.onCompleted: {
				if (layerShell) {
					layerShell.namespace = "shell:notifications"
					layerShell.layer = WlrLayer.Overlay
				}
				followFocus()
			}
			Component.onDestruction: NotificationStore.held = false

			Connections {
				target: Compositor
				function onFocusedScreenChanged() { window.followFocus() }
			}

			Binding {
				target: NotificationStore
				property: "held"
				value: hover.hovered || !!window.replyPopup?.replying
			}

			// The keyboard stays with the user's work, except to write a reply. A click only gives the
			// focus to a window that already accepts it, so this is set while the pointer is on the
			// button. Hyprland gives such a window the focus without a click, so there it waits for one.
			Binding {
				target: window.layerShell
				property: "keyboardFocus"
				value: window.replyPopup && (window.replyPopup.replying || !Compositor.isHyprland)
					? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
				when: !!window.layerShell
			}
			Binding {
				target: window
				property: "focusable"
				value: !!window.replyPopup
				when: !window.layerShell
			}
			HyprlandFocusGrab {
				windows: [window]
				active: !!window.replyPopup?.replying && Compositor.isHyprland
				onCleared: if (window.replyPopup) window.replyPopup.replying = false
			}

			Item {
				id: stack
				anchors { top: parent.top; right: parent.right; margins: window.margin }
				width: Config._.style.notification.width
				height: column.height

				readonly property bool windowActive: Window.active
				onWindowActiveChanged: {
					if (windowActive) window.hadFocus = true
					else if (window.hadFocus && window.replyPopup) window.replyPopup.replying = false
				}

				HoverHandler { id: hover }

				Column {
					id: column
					width: parent.width
					spacing: Config._.style.popup.gap

					Rectangle {
						id: header
						width: parent.width
						height: headerRow.implicitHeight + 2 * Config._.style.widget.margins
						visible: root.popups.length > 1
						radius: Config._.style.panel.radius
						color: Config._.style.notification.bg
						border.color: Config._.style.notification.outline
						border.width: Config._.style.widget.border

						RowLayout {
							id: headerRow
							anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
							anchors.leftMargin: Config._.style.panel.margins * 1.5
							anchors.rightMargin: Config._.style.widget.margins

							Text {
								Layout.fillWidth: true
								uiText: qsTr("%1 notifications").arg(root.popups.length)
								font.pointSize: Config._.style.widget.fontSize - 2
							}

							PanelButton {
								text: qsTr("Clear all")
								onClicked: NotificationStore.dismissPopups()
							}
						}
					}

					ListView {
						id: list
						width: parent.width
						height: Math.min(contentHeight, window.height - 2 * window.margin
							- (header.visible ? header.height + column.spacing : 0))
						spacing: Config._.style.popup.gap
						interactive: contentHeight > height
						clip: interactive
						boundsBehavior: Flickable.StopAtBounds
						model: ScriptModel { values: root.popups }
						QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: Config._.style.primaryFg }

						delegate: NotificationPopup {
							id: popup
							required property var modelData
							notification: modelData
							width: ListView.view.width
							onWantsKeyboardChanged: {
								if (wantsKeyboard) window.replyPopup = popup
								else if (window.replyPopup === popup) window.replyPopup = null
							}
						}

						add: Transition {
							enabled: root.motionDuration > 0
							NumberAnimation { property: "opacity"; from: 0; to: 1; duration: root.motionDuration; easing.type: Easing.OutCubic }
						}
						remove: Transition {
							enabled: root.motionDuration > 0
							NumberAnimation { property: "opacity"; to: 0; duration: root.motionDuration; easing.type: Easing.InCubic }
						}
						displaced: Transition {
							enabled: root.motionDuration > 0
							NumberAnimation { property: "y"; duration: root.motionDuration; easing.type: Easing.OutCubic }
							// Finishes the fade-in of a popup that is moved during it.
							NumberAnimation { property: "opacity"; to: 1; duration: root.motionDuration }
						}
					}
				}
			}
		}
	}
}
