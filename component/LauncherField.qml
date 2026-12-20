import QtQuick
import QtQuick.Controls as QQC
import qs

QQC.TextField {
	id: root

	readonly property var theme: Config._.style

	implicitHeight: Math.max(36, contentHeight + topPadding + bottomPadding)
	leftPadding: theme.panel.margins
	rightPadding: theme.panel.margins
	topPadding: theme.widget.margins
	bottomPadding: theme.widget.margins
	selectByMouse: true

	color: theme.widget.fg
	placeholderTextColor: theme.primaryFg
	font.family: Config._.font.family
	font.pointSize: theme.widget.fontSize
	selectionColor: theme.textSelection.bg
	selectedTextColor: theme.widget.fg

	background: Rectangle {
		radius: root.theme.widget.radius
		color: root.theme.primaryBg
		border.color: root.activeFocus ? root.theme.glass.borderHover : root.theme.widget.outline
		border.width: root.theme.widget.border
		opacity: root.enabled ? 1 : 0.5
	}
}
