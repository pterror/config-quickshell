import QtQuick
import QtQuick.Controls
import qs

Button {
	id: root
	required property string source
	property int size: Config._.style.iconButton.size
	property int maxSize: size
	readonly property bool hovered_: mouseArea.containsMouse
	property var toolTip: undefined
	property alias toolTipPopupType: hint.popupType
	property MouseArea mouseArea: mouseAreaEl
	flat: true
	display: AbstractButton.IconOnly
	width: size
	height: size
	icon.width: maxSize
	icon.height: maxSize
	icon.source: source
	icon.color: Config._.style.widget.fg
	ToolTip {
		id: hint
		parent: root
		popupType: Popup.Item
		x: (root.width - width) / 2
		y: root.height + Config._.style.button.margins
		padding: Config._.style.widget.margins
		delay: Config._.style.tooltip.delay
		timeout: Config._.style.tooltip.timeout
		visible: root.toolTip !== undefined && mouseArea.containsMouse && !mouseArea.pressed
		text: root.toolTip ?? ""

		contentItem: Text {
			text: hint.text
			font.family: Config._.font.family
			font.pointSize: Config._.style.widget.fontSize
			color: Config._.style.tooltip.fg
		}

		background: Rectangle {
			radius: Config._.style.button.radius
			color: Config._.style.tooltip.bg
			border.color: Config._.style.tooltip.outline
			border.width: Config._.style.widget.border
		}
	}

	scale: mouseArea.pressed && !Config._.reducedMotion ? Config._.style.button.pressedScale : 1
	Behavior on scale {
		enabled: !Config._.reducedMotion
		SmoothedAnimation { velocity: Config._.style.button.pressedScaleSpeed }
	}

	background: Rectangle {
		anchors.margins: Config._.style.button.margins
		radius: Config._.style.button.radius
		color: mouseArea.containsMouse ? Config._.style.button.hoverBg : Config._.style.button.bg

		Behavior on color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: Config._.style.button.animationDuration }
		}
	}

	MouseArea {
		id: mouseAreaEl
		anchors.fill: parent
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: root.clicked()
	}
}