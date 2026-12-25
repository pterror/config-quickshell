import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.component
import qs.widget
import qs

DashboardWidget {
	id: root
	implicitWidth: 224
	preferredContentHeight: Math.max(tray.implicitHeight, emptyLabel.implicitHeight) + contentMargins * 2
	settingsFields: [
		{ key: "iconSize", label: qsTr("Icon size (px)"), type: "size", placeholder: qsTr("Theme default") },
	]

	Text {
		id: emptyLabel
		anchors.centerIn: parent
		visible: SystemTray.items.values.length === 0
		text: qsTr("No tray items")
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
			iconSize: root.settings.iconSize >= 6 && root.settings.iconSize <= 50
				? Number(root.settings.iconSize) : Config._.style.trayStatus.iconSize
			fitMenuInWindow: true
			anchorWindow: root.QsWindow.window
			anchorItem: anchorWindow?.contentItem ?? null
			extraGrabWindows: anchorWindow ? [anchorWindow] : []
		}
	}
}
