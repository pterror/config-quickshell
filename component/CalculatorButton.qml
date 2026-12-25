import QtQuick
import qs

Rectangle {
	id: root

	property alias text: label.text
	property alias widget: label.widget
	property alias widgetPart: label.widgetPart
	property alias defaultSize: label.defaultSize
	property alias defaultColor: label.defaultColor
	property bool emphasize: false
	property bool operatorButton: false
	signal clicked()

	implicitWidth: Math.max(48, label.implicitWidth + 8)
	implicitHeight: Math.max(40, label.implicitHeight + 4)
	radius: Config._.style.button.radius
	color: emphasize
		? Config._.style.panel.accent
		: (buttonArea.pressed
			? Config._.style.button.hoverBg
			: (operatorButton
				? Config._.style.panel.bg
				: (buttonArea.containsMouse ? Config._.style.button.hoverBg : Config._.style.button.bg)))
	border.color: emphasize ? Config._.style.panel.accent : Config._.style.button.outline
	border.width: Config._.style.button.border

	WidgetText {
		id: label
		anchors.centerIn: parent
		defaultColor: root.emphasize ? Qt.alpha(Config._.style.panel.bg, 1) : Config._.style.button.fg
		defaultSize: (widget?.configuredTextSize() ?? Config._.style.widget.fontSize) + 1
	}

	MouseArea {
		id: buttonArea
		anchors.fill: parent
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: root.clicked()
	}
}
