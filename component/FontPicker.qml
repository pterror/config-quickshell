import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs
import qs.component as UI

// Chooses an installed font family from a searchable list that shows each one in its own face.
QQC.AbstractButton {
	id: root

	property var theme: Config._.style
	property string family
	signal picked(string family)

	implicitWidth: 220
	implicitHeight: 38
	hoverEnabled: true
	opacity: enabled ? 1 : 0.5
	Keys.onReturnPressed: click()
	Keys.onDownPressed: click()
	onClicked: popup.open()

	contentItem: UI.Text {
		leftPadding: root.theme.panel.margins
		rightPadding: 30
		text: root.family
		textFormat: Text.PlainText
		font.family: root.family
		theme: root.theme
		verticalAlignment: Text.AlignVCenter
		elide: Text.ElideRight
	}

	background: Rectangle {
		radius: root.theme.widget.radius
		color: root.theme.primaryBg
		border.width: root.theme.widget.border
		border.color: root.activeFocus || root.hovered ? root.theme.glass.borderHover : root.theme.widget.outline

		UI.Text {
			anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: root.theme.panel.margins }
			text: "▾"
			theme: root.theme
		}
	}

	PanelPopup {
		id: popup
		theme: root.theme
		y: root.height + 4
		margins: 4
		width: Math.max(root.width, 220)
		height: Math.min(320, (QQC.Overlay.overlay?.height ?? 320) - 8)
		padding: root.theme.widget.margins
		focus: true

		onAboutToShow: {
			filter.clear()
			list.currentIndex = list.model.indexOf(root.family)
			list.positionViewAtIndex(list.currentIndex, ListView.Center)
		}
		onOpened: filter.forceActiveFocus()
		onClosed: root.forceActiveFocus()

		function choose(index: int) {
			const family = list.model[index]
			if (family === undefined) return
			root.picked(family)
			close()
		}

		contentItem: ColumnLayout {
			spacing: root.theme.widget.margins

			LauncherField {
				id: filter
				theme: root.theme
				Layout.fillWidth: true
				placeholderText: Config.speak(qsTr("Search fonts"))
				Accessible.name: placeholderText
				onTextEdited: list.currentIndex = list.count ? 0 : -1
				onAccepted: popup.choose(list.currentIndex)
				Keys.onDownPressed: list.incrementCurrentIndex()
				Keys.onUpPressed: list.decrementCurrentIndex()
			}

			ListView {
				id: list
				Layout.fillWidth: true
				Layout.fillHeight: true
				clip: true
				boundsBehavior: Flickable.StopAtBounds
				model: {
					const words = filter.text.toLowerCase().split(/\s+/)
					return Qt.fontFamilies().filter(family => words.every(word => family.toLowerCase().includes(word)))
				}
				QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: root.theme.primaryFg }

				delegate: QQC.ItemDelegate {
					id: option
					required property string modelData
					required property int index
					width: ListView.view.width
					height: 32
					highlighted: ListView.isCurrentItem
					focusPolicy: Qt.NoFocus
					onClicked: popup.choose(index)

					contentItem: UI.Text {
						text: option.modelData
						textFormat: Text.PlainText
						font.family: option.modelData
						theme: root.theme
						verticalAlignment: Text.AlignVCenter
						elide: Text.ElideRight
					}

					background: Rectangle {
						radius: root.theme.widget.radius
						color: option.highlighted || option.hovered ? root.theme.widget.hoverBg : "transparent"
					}
				}
			}
		}
	}
}
