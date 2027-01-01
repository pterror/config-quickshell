import QtQuick
import QtQuick.Controls as QQC
import qs.component
import qs

QQC.Button {
	id: root

	property var theme: Config._.style
	property bool styleLabel: true
	leftPadding: theme.button.margins * 2
	rightPadding: leftPadding
	topPadding: theme.button.margins
	bottomPadding: topPadding
	hoverEnabled: true
	Keys.onReturnPressed: click()
	Keys.onEnterPressed: click()
	opacity: enabled ? 1 : 0.5

	contentItem: Text {
		uiText: root.text
		styleLabel: root.styleLabel && /[a-z]/i.test(root.text)
		textFormat: Text.PlainText
		elide: Text.ElideRight
		theme: root.theme
		color: root.theme.button.fg
		horizontalAlignment: Text.AlignHCenter
		verticalAlignment: Text.AlignVCenter
	}

	background: Rectangle {
		radius: root.theme.button.radius
		// The theme may have no button outline, but keyboard focus still has to show.
		border.width: root.visualFocus ? Math.max(1, root.theme.button.border) : root.theme.button.border
		border.color: root.activeFocus ? root.theme.glass.borderHover : root.theme.button.outline
		color: root.down || root.hovered ? root.theme.button.hoverBg : root.theme.button.bg

		Behavior on color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: root.theme.button.animationDuration }
		}
	}
}
