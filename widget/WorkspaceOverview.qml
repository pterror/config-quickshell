import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.io
import qs.component
import qs
import "root:/library/Applications.mjs" as Applications

Widget {
	id: root
	required property int workspaceId
	property string workspaceName: ""
	required property int workspaceWidth
	required property int workspaceHeight
	required property var clients
	property bool special: false
	property bool livePreviews: Config._.liveWindowPreviews
	property bool fitHeight: false
	property bool framed: true
	property bool highlighted: false
	property bool showLabel: true
	property bool activateWindows: true
	property bool closeOverviewOnActivate: true
	property bool captureEnabled: true
	readonly property real widthScale: width / Math.max(1, workspaceWidth)
	readonly property real previewScale: fitHeight ? Math.min(widthScale, height / Math.max(1, workspaceHeight)) : widthScale
	readonly property real previewX: (width - workspaceWidth * previewScale) / 2
	readonly property real previewY: (height - workspaceHeight * previewScale) / 2
	anchors.margins: 0
	clip: true
	color: mouseArea.containsMouse ? Config._.style.widget.hoverBg : (framed ? Config._.style.widget.bg : "transparent")
	border.color: highlighted || activeFocus ? Config._.style.accentFg : special ? Config._.style.workspacesOverview.specialOutline : Config._.style.widget.outline
	border.width: !framed ? 0 : special ? Config._.style.workspacesOverview.specialBorder : Config._.style.widget.border
	Behavior on color { PropertyAnimation { duration: 100 } }
	width: 200
	height: workspaceHeight * widthScale
	activeFocusOnTab: true
	Accessible.role: Accessible.Button
	Accessible.name: qsTr("Switch to workspace %1").arg(workspaceName || String(workspaceId))
	Accessible.onPressAction: activateWorkspace()
	Keys.onReturnPressed: activateWorkspace()
	Keys.onSpacePressed: activateWorkspace()

	function activateWorkspace() {
		Config.services.compositor.focusWorkspace(workspaceName || String(workspaceId))
		if (closeOverviewOnActivate) Config._.workspacesOverview.visible = false
	}

	Text {
		visible: root.showLabel && root.special
		text: root.workspaceName.replace(/^special:/i, "")
		color: Config._.style.workspacesOverview.specialOutline
		anchors.top: parent.top
		anchors.left: parent.left
		anchors.margins: 2
		font.pixelSize: Config._.style.widget.fontSize
		z: 1
	}

	MouseArea {
		id: mouseArea
		hoverEnabled: true
		anchors.fill: parent
		cursorShape: Qt.PointingHandCursor
		onClicked: root.activateWorkspace()
	}

	Repeater {
		model: clients

		ClippingRectangle {
			id: rect
			required property var modelData
			x: root.previewX + modelData.x * root.previewScale
			y: root.previewY + modelData.y * root.previewScale
			width: modelData.width * root.previewScale
			height: modelData.height * root.previewScale
			radius: Config._.style.widget.radius

			ScreencopyView {
				anchors.fill: parent
				captureSource: root.captureEnabled ? modelData.toplevel : null
				live: root.livePreviews

				Rectangle {
					anchors.fill: parent
					color: root.activateWindows && windowMouseArea.containsMouse ? Config._.style.widget.hoverBg : "transparent"
					Behavior on color { PropertyAnimation { duration: 150 } }
				}

				Image {
					readonly property int size: Math.max(1, Math.min(parent.height, parent.width, Config._.style.icon.size))
					anchors.verticalCenter: parent.verticalCenter
					anchors.horizontalCenter: parent.horizontalCenter
					source: Quickshell.iconPath(Applications.guessIcon(modelData.class))
					width: size
					height: size
					sourceSize: Qt.size(width, height)
					cache: false
				}
			}

			MouseArea {
				id: windowMouseArea
				enabled: root.activateWindows
				hoverEnabled: true
				anchors.fill: parent
				cursorShape: Qt.PointingHandCursor
				onClicked: {
					WindowIndex.focusWindow(modelData.address)
					if (root.closeOverviewOnActivate) Config._.workspacesOverview.visible = false
				}
			}
		}
	}
}
