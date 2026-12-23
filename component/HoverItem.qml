import QtQuick
import QtQuick.Controls
import qs.component
import qs

Button {
	default property alias content: mouseArea.children
	property bool alias: false
	property string toolTip: ""
	property bool toolTipBelow: true
	property bool active: false
	property color activeBg: Config._.style.barItem.hoverBg
	property color activeHoverBg: activeBg
	property int contentMargin: Config._.style.barItem.margins
	property var inner: mouseArea.children[0]
	id: root
	flat: true
	implicitWidth: (inner?.implicitWidth ?? 0) + contentMargin * 2
	implicitHeight: (inner?.implicitHeight ?? 0) + contentMargin * 2
	display: AbstractButton.TextOnly
	background: Rectangle {
		anchors.margins: Config._.style.button.margins
		radius: Config._.style.button.radius
		color: mouseArea.containsMouse
			? (root.active ? root.activeHoverBg : Config._.style.barItem.hoverBg)
			: (root.active ? root.activeBg : Config._.style.barItem.bg)
	}

	scale: mouseArea.pressed && !Config._.reducedMotion ? Config._.style.button.pressedScale : 1
	Behavior on scale { SmoothedAnimation { velocity: Config._.style.button.pressedScaleSpeed } }

	ToolTip {
		id: hint
		parent: root
		popupType: Popup.Window
		x: (root.width - width) / 2
		y: root.toolTipBelow ? root.height + Config._.style.popup.gap : -height - Config._.style.popup.gap
		padding: Config._.style.widget.margins
		delay: Config._.style.tooltip.delay
		timeout: Config._.style.tooltip.timeout
		text: root.toolTip
		visible: text !== "" && mouseArea.containsMouse && !mouseArea.pressed && !root.active

		contentItem: Text {
			text: hint.text
			textFormat: Text.PlainText
			color: Config._.style.tooltip.fg
		}

		background: Rectangle {
			radius: Config._.style.button.radius
			color: Config._.style.tooltip.bg
			border.color: Config._.style.tooltip.outline
			border.width: Config._.style.widget.border
		}
	}

	MouseArea {
		id: mouseArea
		hoverEnabled: true
		anchors.fill: parent
		anchors.margins: root.contentMargin
		cursorShape: Qt.PointingHandCursor
		onClicked: root.clicked()
	}
}
