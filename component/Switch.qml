import QtQuick
import QtQuick.Controls as QQC
import qs

QQC.Switch {
	id: root

	readonly property var theme: Config._.style

	implicitWidth: 42
	implicitHeight: 24
	padding: 0
	leftPadding: 0
	rightPadding: 0
	topPadding: 0
	bottomPadding: 0
	hoverEnabled: true

	indicator: Rectangle {
		implicitWidth: 42
		implicitHeight: 24
		radius: height / 2
		color: root.checked ? root.theme.primaryHoverBg : root.theme.primaryBg
		border.width: root.theme.widget.border
		border.color: root.activeFocus || root.hovered
			? root.theme.glass.borderHover : root.theme.widget.outline
		opacity: root.enabled ? 1 : 0.5

		Behavior on color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: root.theme.button.animationDuration }
		}

		Behavior on border.color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: root.theme.button.animationDuration }
		}

		Rectangle {
			x: 3 + root.visualPosition * (parent.width - width - 6)
			y: 3
			width: 18
			height: 18
			radius: height / 2
			color: root.checked ? root.theme.widget.fg : root.theme.secondaryFg

			Behavior on x {
				enabled: !Config._.reducedMotion && !root.pressed
				NumberAnimation { duration: root.theme.button.animationDuration; easing.type: Easing.OutCubic }
			}

			Behavior on color {
				enabled: !Config._.reducedMotion
				ColorAnimation { duration: root.theme.button.animationDuration }
			}
		}

		MouseArea {
			enabled: false
			anchors.fill: parent
			cursorShape: Qt.PointingHandCursor
		}
	}

	contentItem: Item {}
}
