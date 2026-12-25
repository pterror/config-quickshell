import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.component

RowLayout {
	id: root
	Layout.fillHeight: true
	property int iconSize: Config._.style.trayStatus.iconSize
	property bool fitMenuInWindow: false
	property QsWindow anchorWindow: null
	property Item anchorItem: null
	property list<var> extraGrabWindows: []

	Repeater {
		model: SystemTray.items.values

		HoverIcon {
			id: icon
			required property var modelData
			source: modelData.icon
			size: root.iconSize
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
				PopupWindow {
					id: menuPopup
					anchor.window: root.anchorWindow
					readonly property point origin: icon.mapToItem(root.anchorItem, 0, 0)
					anchor.rect.x: Math.max(0, Math.min((root.anchorWindow?.width ?? 0) - implicitWidth,
						origin.x + (icon.width - implicitWidth) / 2))
					anchor.rect.y: !root.fitMenuInWindow || origin.y + icon.height + Config._.style.popup.gap + implicitHeight <= (root.anchorWindow?.height ?? 0)
						? origin.y + icon.height + Config._.style.popup.gap : origin.y - implicitHeight - Config._.style.popup.gap
					extraGrabWindows: root.extraGrabWindows
					visible: true
					onDismissed: Qt.callLater(() => menuLoader.active = false)
					TrayMenu {
						menu: icon.modelData.menu
						onTriggered: menuLoader.active = false
					}
				}
			}
		}
	}
}
