import QtQuick
import QtQuick.Controls as QQC
import qs.component
import qs

QQC.Button {
	id: root

	readonly property var theme: Config._.style
	leftPadding: theme.button.margins * 2
	rightPadding: leftPadding
	topPadding: theme.button.margins
	bottomPadding: topPadding
	hoverEnabled: true
	opacity: enabled ? 1 : 0.5

	contentItem: Text {
		text: root.text
		textFormat: Text.PlainText
		elide: Text.ElideRight
		color: root.theme.button.fg
		horizontalAlignment: Text.AlignHCenter
		verticalAlignment: Text.AlignVCenter
	}

	background: Rectangle {
		radius: root.theme.button.radius
		border.width: root.theme.button.border
		border.color: root.activeFocus ? root.theme.glass.borderHover : root.theme.button.outline
		color: root.down || root.hovered ? root.theme.button.hoverBg : root.theme.button.bg

		Behavior on color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: root.theme.button.animationDuration }
		}
	}
}
