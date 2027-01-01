import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.component

RowLayout {
	id: root
	Layout.fillHeight: true
	property int iconSize: Config._.style.trayStatus.iconSize
	// The item to keep menus inside of, in its own window. Without one, they are windows at anchorItem.
	property Item menuArea: null
	// What an open menu covers, if it is in menuArea.
	property Item menuSurface: null
	property QsWindow anchorWindow: null
	property Item anchorItem: null
	property list<var> extraGrabWindows: []

	Repeater {
		model: SystemTray.items

		HoverIcon {
			id: icon
			required property var modelData
			source: modelData.icon
			size: root.iconSize
			// Any other color would be painted over the whole icon, in place of the program's own.
			icon.color: "transparent"
			toolTip: menuLoader.active ? undefined : modelData.tooltipTitle || modelData.title || modelData.id
			toolTipPopupType: root.menuArea ? Popup.Item : Popup.Window
			Accessible.name: toolTip ?? ""
			mouseArea.acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

			function toggleMenu() {
				if (!modelData.hasMenu) return
				if (!menuLoader.active) menuLoader.loading = true
				else menuLoader.active = false
			}

			// StatusNotifierItem click semantics: primary activates unless the item
			// is menu-only, middle is secondary activation, right opens the menu.
			Connections {
				target: icon.mouseArea
				function onClicked(mouse) {
					if (mouse.button === Qt.RightButton) icon.toggleMenu()
					else if (mouse.button === Qt.MiddleButton) icon.modelData.secondaryActivate()
					else if (icon.modelData.onlyMenu) icon.toggleMenu()
					else icon.modelData.activate()
				}
			}

			LazyLoader {
				id: menuLoader
				component: root.menuArea ? innerMenu : windowMenu
			}

			Component {
				id: windowMenu
				PopupWindow {
					anchor.window: root.anchorWindow
					readonly property point origin: icon.mapToItem(root.anchorItem, 0, 0)
					anchor.rect.x: Math.max(0, Math.min((root.anchorWindow?.width ?? 0) - implicitWidth,
						origin.x + (icon.width - implicitWidth) / 2))
					anchor.rect.y: origin.y + icon.height + Config._.style.popup.gap
					extraGrabWindows: root.extraGrabWindows
					visible: true
					onDismissed: Qt.callLater(() => menuLoader.active = false)
					TrayMenu {
						menu: icon.modelData.menu
						onTriggered: menuLoader.active = false
					}
				}
			}

			Component {
				id: innerMenu
				PanelPopup {
					id: panel
					readonly property int gap: Config._.style.popup.gap
					readonly property point origin: icon.mapToItem(root.menuArea, 0, 0)
					readonly property real below: origin.y + icon.height + gap
					// On the icon, whose own press closes the menu again.
					parent: icon
					x: Math.max(gap, Math.min(root.menuArea.width - width - gap, origin.x + (icon.width - width) / 2)) - origin.x
					y: (below + height + gap <= root.menuArea.height ? below : Math.max(gap, origin.y - height - gap)) - origin.y
					padding: 0
					focus: true
					closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
					Component.onCompleted: {
						open()
						root.menuSurface = background
					}
					Component.onDestruction: if (root?.menuSurface === background) root.menuSurface = null
					onClosed: Qt.callLater(() => menuLoader.active = false)
					contentItem: TrayMenu {
						menu: icon.modelData.menu
						onTriggered: panel.close()
					}
				}
			}
		}
	}
}
