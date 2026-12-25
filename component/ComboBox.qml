import QtQuick
import QtQuick.Controls as QQC
import qs
import qs.component as UI

QQC.ComboBox {
	id: root

	property var theme: Config._.style

	implicitHeight: 38
	hoverEnabled: true

	font.family: Config._.font.family
	font.pointSize: Config._.style.widget.fontSize

	contentItem: UI.Text {
		theme: root.theme
		leftPadding: root.theme.panel.margins
		rightPadding: 30
		text: root.displayText
		textFormat: Text.PlainText
		verticalAlignment: Text.AlignVCenter
		elide: Text.ElideRight
		font: root.font
	}

	indicator: UI.Text {
		x: root.width - width - root.theme.panel.margins
		y: root.height / 2 - height / 2
		text: "▾"
		theme: root.theme
		font: root.font
		rotation: root.popup.visible ? 180 : 0

		Behavior on rotation {
			enabled: !Config._.reducedMotion
			NumberAnimation { duration: root.theme.button.animationDuration; easing.type: Easing.OutCubic }
		}
	}

	background: Rectangle {
		radius: root.theme.widget.radius
		color: root.theme.primaryBg
		border.width: root.theme.widget.border
		border.color: root.activeFocus || root.hovered
			? root.theme.glass.borderHover : root.theme.widget.outline

		Behavior on border.color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: root.theme.button.animationDuration }
		}
	}

	popup: PanelPopup {
		theme: root.theme
		y: root.height + 4
		width: root.width
		padding: root.theme.widget.margins

		contentItem: ListView {
			clip: true
			implicitHeight: Math.min(root.count * root.implicitHeight, 240)
			model: root.popup.visible ? root.delegateModel : null
			currentIndex: root.highlightedIndex
			boundsBehavior: Flickable.StopAtBounds
			QQC.ScrollBar.vertical: QQC.ScrollBar {
				palette.mid: root.theme.primaryFg
			}
		}
	}

	delegate: QQC.ItemDelegate {
		required property var modelData
		required property int index
		width: ListView.view?.width ?? root.width
		height: root.implicitHeight
		highlighted: root.highlightedIndex === index

		contentItem: UI.Text {
			text: root.textRole ? parent.modelData[root.textRole] : parent.modelData
			theme: root.theme
			elide: Text.ElideRight
			textFormat: Text.PlainText
			verticalAlignment: Text.AlignVCenter
			font: root.font
		}

		background: Rectangle {
			radius: root.theme.widget.radius
			color: parent.highlighted || parent.hovered ? root.theme.widget.hoverBg : "transparent"

			Behavior on color {
				enabled: !Config._.reducedMotion
				ColorAnimation { duration: root.theme.button.animationDuration }
			}
		}
	}
}
