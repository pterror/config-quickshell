import QtQuick
import qs
import QtQuick.Layouts
import qs.component
import qs.component as UI
import qs.io
import qs.widget.settings

// Shows every control in control/ with its live value and what it reports. Nothing here drives
// anything in the shell.
Item {
	id: root

	readonly property SettingsTheme theme: SettingsTheme {}
	signal closeRequested()

	readonly property var _ranges: [
		{ label: qsTr("0 to 1"), from: 0, to: 1, stepSize: 0, start: 0.3 },
		{ label: qsTr("-50 to 50 in steps of 5"), from: -50, to: 50, stepSize: 5, start: 10 },
		{ label: qsTr("Without ends"), from: -Infinity, to: Infinity, stepSize: 1, start: 0 },
	]
	readonly property var range: _ranges[ranges.currentIndex]

	Shortcut { sequence: "Escape"; onActivated: root.closeRequested() }

	component Label: UI.Text {
		theme: root.theme.style
		textFormat: Text.PlainText
		horizontalAlignment: Text.AlignLeft
		Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
	}

	// A control, its value, and the last things it reported.
	component Card: Rectangle {
		id: card
		property string name
		property string status
		property bool fellBack: false
		property var _log: []
		default property alias content: slot.data
		property alias actions: buttons.data

		function report(event: string) { _log = [event].concat(_log).slice(0, 4) }

		implicitWidth: 260
		implicitHeight: 300
		radius: root.theme.style.widget.radius
		color: root.theme.style.primaryBg
		border.width: root.theme.style.widget.border
		border.color: root.theme.style.widget.outline

		ColumnLayout {
			anchors.fill: parent
			anchors.margins: root.theme.style.panel.margins

			Label {
				Layout.fillWidth: true
				uiText: card.name
				font.bold: true
				elide: Text.ElideRight
			}

			Label {
				visible: card.fellBack
				Layout.fillWidth: true
				wrapMode: Text.Wrap
				uiText: qsTr("Didn't load, so this is the plain one. The log says why.")
			}

			Item {
				id: slot
				Layout.fillWidth: true
				Layout.fillHeight: true
			}

			RowLayout {
				Layout.fillWidth: true
				Label {
					Layout.fillWidth: true
					text: card.status
					elide: Text.ElideRight
				}
				RowLayout { id: buttons }
			}

			Label {
				id: log
				Layout.fillWidth: true
				Layout.preferredHeight: 4 * metrics.lineSpacing
				verticalAlignment: Text.AlignTop
				opacity: 0.75
				text: card._log.join("\n") || Config.speak(qsTr("Nothing reported yet"))

				FontMetrics { id: metrics; font: log.font }
			}
		}
	}

	ColumnLayout {
		anchors.fill: parent
		anchors.margins: root.theme.style.panel.margins * 2
		spacing: root.theme.style.panel.margins

		RowLayout {
			Label { uiText: qsTr("Range of the values") }
			UI.ComboBox {
				id: ranges
				theme: root.theme.style
				Layout.preferredWidth: 220
				model: root._ranges
				textRole: "label"
				Accessible.name: qsTr("Range of the values")
			}
		}

		Flickable {
			id: scroller
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			contentHeight: cards.implicitHeight
			boundsBehavior: Flickable.StopAtBounds

			Flow {
				id: cards
				width: scroller.width
				spacing: root.theme.style.panel.margins

				Repeater {
					model: Controls.controls.value

					Card {
						id: valueCard
						required property string modelData
						property real source: root.range.start
						name: modelData
						status: qsTr("%1 = %2%3").arg("value").arg(+input.value.toFixed(3)).arg(input.pressed ? qsTr(", pressed") : "")
						fellBack: input.fellBack
						actions: UI.PanelButton {
							theme: root.theme.style
							text: qsTr("Reset")
							Accessible.name: qsTr("Reset %1 from outside").arg(valueCard.name)
							// Shows whether the control still follows what it drives after being used.
							onClicked: valueCard.source = root.range.start
						}

						ValueInput {
							id: input
							anchors.centerIn: parent
							width: Math.min(implicitWidth, parent.width)
							height: Math.min(implicitHeight, parent.height)
							control: valueCard.modelData
							label: valueCard.modelData
							from: root.range.from
							to: root.range.to
							stepSize: root.range.stepSize
							value: valueCard.source
							text: +value.toFixed(3)
							onMoved: {
								valueCard.source = value
								valueCard.report(`moved() ${+value.toFixed(3)}`)
							}
							onPressedChanged: valueCard.report(`pressed ${pressed}`)
						}
					}
				}

				Repeater {
					model: Controls.controls.button

					Card {
						id: buttonCard
						required property string modelData
						property int clicks: 0
						property int cancels: 0
						name: modelData
						status: qsTr("%1 clicked, %2 canceled").arg(clicks).arg(cancels)
						fellBack: button.fellBack

						ButtonInput {
							id: button
							anchors.centerIn: parent
							width: Math.min(implicitWidth, parent.width)
							height: Math.min(implicitHeight, parent.height)
							control: buttonCard.modelData
							label: buttonCard.modelData
							text: qsTr("Do something")
							onClicked: {
								++buttonCard.clicks
								buttonCard.report("clicked()")
							}
							onCanceled: {
								++buttonCard.cancels
								buttonCard.report("canceled()")
							}
						}
					}
				}

				Repeater {
					model: Controls.controls.text

					Card {
						id: textCard
						required property string modelData
						name: modelData
						status: qsTr("text = “%1”").arg(field.text)
						fellBack: field.fellBack

						TextFieldInput {
							id: field
							anchors.centerIn: parent
							width: Math.min(implicitWidth, parent.width)
							height: Math.min(implicitHeight, parent.height)
							control: textCard.modelData
							label: textCard.modelData
							onTextEdited: textCard.report(`textEdited() “${text}”`)
							onAccepted: textCard.report(`accepted() “${text}”`)
						}
					}
				}

				Card {
					id: clockCard
					name: "AnalogClock"
					status: new Date(clock.value).toLocaleTimeString(Qt.locale(), "hh:mm:ss")

					AnalogClock {
						id: clock
						radius: 70
						tickHeight: 14
						anchors.centerIn: parent
						onPressedChanged: clockCard.report(`pressed ${pressed}`)
					}
				}
			}
		}
	}
}
