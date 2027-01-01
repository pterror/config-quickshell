import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 224
	preferredContentHeight: Math.max(tray.implicitHeight, emptyLabel.implicitHeight) + contentMargins * 2
	minimumContentHeight: preferredContentHeight
	minimumContentWidth: 60

	// The icons have a size, in pixels, but no color.
	function partStyle(part: string): var {
		return part === "icons" ? { size: settings.iconSize } : ({})
	}

	function savePartStyles(names: var, change: var, preview: bool) {
		if (names.includes("icons") && "size" in change) saveSettings({ iconSize: change.size }, preview)
	}

	// The icons open their own menus.
	function ownsRightClick(point: point): bool {
		return !editing && tray.contains(tray.mapFromItem(root, point))
	}

	WidgetText {
		id: emptyLabel
		widget: root
		anchors.centerIn: parent
		visible: SystemTray.items.values.length === 0
		uiText: qsTr("No tray items")
	}

	Flickable {
		id: scroll
		anchors.fill: parent
		contentWidth: tray.implicitWidth
		contentHeight: height
		interactive: contentWidth > width
		flickableDirection: Flickable.HorizontalFlick
		boundsBehavior: Flickable.StopAtBounds
		visible: SystemTray.items.values.length > 0
		clip: true
		WheelHandler {
			enabled: scroll.interactive
			onWheel: event => {
				const delta = event.pixelDelta.x || event.pixelDelta.y || (event.angleDelta.x || event.angleDelta.y) / 3
				scroll.contentX = Math.max(0, Math.min(scroll.contentWidth - scroll.width, scroll.contentX - delta))
			}
		}

		TrayStatus {
			id: tray
			width: implicitWidth
			height: implicitHeight
			anchors.verticalCenter: parent.verticalCenter
			readonly property string widgetPart: "icons"
			readonly property real defaultSize: Config._.style.trayStatus.iconSize
			iconSize: root.partSize(widgetPart, defaultSize)
			// A menu window would take the overlay's focus grab, which closes the overlay.
			menuArea: root.QsWindow.window?.contentItem ?? null
			onMenuSurfaceChanged: if (root.editor) root.editor.widgetMenu = menuSurface
		}

		PartOutline {
			anchors.fill: tray
			widget: root
			part: tray.widgetPart
		}
	}
}
