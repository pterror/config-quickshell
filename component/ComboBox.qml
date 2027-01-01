import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import qs
import qs.component as UI

QQC.ComboBox {
	id: root

	// Keep the model and displayText literal for selection and accessibility.
	property bool styleLabels: false

	property var theme: Config._.style

	implicitHeight: 38
	hoverEnabled: true

	font.family: Config._.font.family
	font.pointSize: Config._.style.widget.fontSize

	// Keep source indices so filtering never changes the selection or the
	// index delivered by activated(), including when two labels are alike.
	readonly property var matches: {
		if (!popup.visible || !search.text.trim()) return null
		const terms = search.text.toLowerCase().trim().split(/\s+/)
		const indices = []
		for (let i = 0; i < count; ++i) {
			const label = textAt(i)
			const words = [label, valueRole ? valueAt(i) : "", styleLabels ? Config.speak(label) : ""].join(" ").toLowerCase()
			if (terms.every(term => words.includes(term))) indices.push(i)
		}
		return indices
	}

	onMatchesChanged: {
		list.resetHighlight()
		if (matches) list.positionViewAtBeginning()
	}

	Keys.onPressed: event => {
		if (event.text && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
			popup.open()
			search.forceActiveFocus()
			search.insert(search.cursorPosition, event.text)
			event.accepted = true
		}
	}

	contentItem: UI.Text {
		theme: root.theme
		leftPadding: root.theme.panel.margins
		rightPadding: 30
		uiText: root.displayText
		styleLabel: root.styleLabels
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

		focus: true
		margins: 4

		onAboutToShow: search.clear()
		onOpened: search.forceActiveFocus()

		contentItem: ColumnLayout {
			spacing: root.theme.widget.margins

			UI.LauncherField {
				id: search
				Layout.fillWidth: true
				theme: root.theme
				placeholderText: Config.speak(qsTr("Filter…"))
				Accessible.name: placeholderText
				focus: true
				onAccepted: list.currentItem?.click()
				Keys.onDownPressed: list.move(1)
				Keys.onUpPressed: list.move(-1)
				Keys.onEscapePressed: root.popup.close()
			}

			ListView {
				id: list
				Layout.fillWidth: true
				Layout.preferredHeight: Math.min((root.matches?.length ?? root.count) * root.implicitHeight, 240)
				clip: true
				model: root.popup.visible ? root.delegateModel : null
				onCountChanged: resetHighlight()
				highlightMoveDuration: 0
				boundsBehavior: Flickable.StopAtBounds

				function resetHighlight() {
					currentIndex = root.matches ? (root.matches[0] ?? -1) : root.currentIndex
				}

				function move(step: int) {
					const matches = root.matches
					const next = (matches ? matches.indexOf(currentIndex) : currentIndex) + step
					if (next >= 0 && next < (matches?.length ?? count)) currentIndex = matches ? matches[next] : next
				}

				QQC.ScrollBar.vertical: QQC.ScrollBar {
					palette.mid: root.theme.primaryFg
				}
			}

			UI.Text {
				visible: root.matches?.length === 0
				uiText: qsTr("No matches")
				theme: root.theme
			}
		}
	}

	delegate: QQC.ItemDelegate {
		required property var modelData
		required property int index
		width: ListView.view?.width ?? root.width
		visible: !root.matches || root.matches.includes(index)
		height: visible ? root.implicitHeight : 0
		focusPolicy: Qt.NoFocus
		highlighted: ListView.isCurrentItem

		contentItem: UI.Text {
			uiText: root.textRole ? parent.modelData[root.textRole] : parent.modelData
			styleLabel: root.styleLabels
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
