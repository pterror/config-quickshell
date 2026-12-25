import QtQuick
import QtQuick.Layouts
import qs.io
import qs.component
import qs

// Events/reminders list. Add a title + datetime, sorted soonest-first; past events are
// visually dimmed with a one-click "done" to clear them. The events live in EventStore, and
// DueAlerts alerts when one comes due.
DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 280
	preferredContentHeight: 280

	property bool whenInvalid: false
	readonly property color textColor: configuredColor("textColor", Config._.style.widget.fg)
	readonly property list<var> sortedEvents: EventStore.events.slice().sort((a, b) => a.when - b.when)

	function addEvent() {
		const title = titleInput.text.trim()
		if (title.length === 0) return
		const when = EventStore.parseWhen(whenInput.text)
		whenInvalid = isNaN(when)
		if (whenInvalid) return
		EventStore.add(title, when)
		titleInput.text = ""
		whenInput.text = ""
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		RowLayout {
			Layout.fillWidth: true
			spacing: 4

			Rectangle {
				Layout.fillWidth: true
				implicitHeight: titleInput.implicitHeight + Config._.style.widget.margins * 2
				radius: Config._.style.widget.radius
				color: Config._.style.widget.bg
				border.color: Config._.style.widget.outline
				border.width: Config._.style.widget.border

				TextInput {
					id: titleInput
					anchors.fill: parent
					anchors.margins: Config._.style.widget.margins
					color: root.textColor
					font.family: Config._.font.family
					font.pointSize: root.configuredTextSize()
					selectByMouse: true
					onAccepted: root.addEvent()

					Text {
						visible: titleInput.text.length === 0
						text: "Event title…"
						color: root.textColor
						font.italic: true
						font.family: Config._.font.family
						font.pointSize: root.configuredTextSize()
					}
				}
			}

			Rectangle {
				Layout.preferredWidth: Math.min(whenPlaceholder.implicitWidth + Config._.style.widget.margins * 2 + 2, root.width * 0.6)
				implicitHeight: whenInput.implicitHeight + Config._.style.widget.margins * 2
				radius: Config._.style.widget.radius
				color: Config._.style.widget.bg
				border.color: root.whenInvalid ? Config._.style.widget.accent : Config._.style.widget.outline
				border.width: Config._.style.widget.border

				TextInput {
					id: whenInput
					anchors.fill: parent
					anchors.margins: Config._.style.widget.margins
					color: root.textColor
					font.family: Config._.font.family
					font.pointSize: root.configuredTextSize()
					selectByMouse: true
					onTextChanged: root.whenInvalid = false
					onAccepted: root.addEvent()

					Text {
						id: whenPlaceholder
						visible: whenInput.text.length === 0
						text: "YYYY-MM-DD HH:MM"
						color: root.textColor
						font.italic: true
						font.family: Config._.font.family
						font.pointSize: root.configuredTextSize() - 2
					}
				}
			}

			Text {
				text: "+"
				color: addArea.containsMouse ? Config._.style.panel.accent : Config._.style.panel.fg
				font.family: Config._.font.family
				font.pointSize: root.configuredTextSize() + 6
				MouseArea {
					id: addArea
					anchors.fill: parent
					anchors.margins: -4
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: root.addEvent()
				}
			}
		}

		Text {
			Layout.fillWidth: true
			visible: root.whenInvalid
			text: qsTr("Enter the date as YYYY-MM-DD HH:MM")
			color: Config._.style.widget.accent
			font.pointSize: root.configuredTextSize() - 2
			wrapMode: Text.Wrap
		}

		ListView {
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			spacing: 2
			model: root.sortedEvents

			delegate: Rectangle {
				id: eventRow
				required property var modelData
				property bool isPast: modelData.when < Number(Time.time)

				width: ListView.view.width
				height: Math.max(36, eventDetails.implicitHeight + 12)
				radius: Config._.style.widget.radius
				color: Config._.style.widget.bg
				opacity: isPast ? 0.75 : 1

				RowLayout {
					anchors.fill: parent
					anchors.margins: 6
					spacing: 6

					ColumnLayout {
						id: eventDetails
						Layout.fillWidth: true
						spacing: 0

						Text {
							Layout.fillWidth: true
							text: eventRow.modelData.title
							textFormat: Text.PlainText
							color: root.textColor
							font.family: Config._.font.family
							font.pointSize: root.configuredTextSize()
							elide: Text.ElideRight
						}
						Text {
							Layout.fillWidth: true
							text: Config.formatDateTime(new Date(eventRow.modelData.when), Locale.ShortFormat)
							color: root.textColor
							font.family: Config._.font.family
							font.pointSize: root.configuredTextSize() - 2
						}
					}

					Text {
						text: "×"
						color: deleteArea.containsMouse ? Config._.style.panel.accent : Config._.style.widget.fg
						font.pointSize: root.configuredTextSize() + 1
						MouseArea {
							id: deleteArea
							anchors.fill: parent
							anchors.margins: -4
							hoverEnabled: true
							cursorShape: Qt.PointingHandCursor
							onClicked: EventStore.remove(eventRow.modelData.id)
						}
					}
				}
			}
		}
	}
}
