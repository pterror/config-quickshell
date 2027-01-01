import QtQuick
import qs

Rectangle {
	id: root

	property alias text: label.text
	property alias uiText: label.uiText
	property alias widget: label.widget
	property alias widgetPart: label.widgetPart
	property alias defaultSize: label.defaultSize
	property alias defaultColor: label.defaultColor
	property bool enabled: true
	signal clicked()

	implicitWidth: label.implicitWidth + Config._.style.button.margins * 4
	implicitHeight: label.implicitHeight + Config._.style.button.margins * 2
	opacity: enabled ? 1 : 0.4
	radius: Config._.style.button.radius
	color: buttonArea.containsMouse ? Config._.style.button.hoverBg : Config._.style.button.bg
	border.color: Config._.style.button.outline
	border.width: Config._.style.button.border

	WidgetText {
		id: label
		anchors.centerIn: parent
		defaultSize: Config._.style.widget.fontSize
		defaultColor: Config._.style.button.fg
	}

	MouseArea {
		id: buttonArea
		anchors.fill: parent
		enabled: root.enabled
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor
		onClicked: root.clicked()
	}
}
