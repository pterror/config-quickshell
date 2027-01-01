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
	preferredContentHeight: Math.max(280, minimumContentHeight)
	minimumContentWidth: Math.max(160, whenPlaceholder.implicitWidth * 1.7 + 2 * contentMargins)
	// Room for the inputs and an event.
	minimumContentHeight: entry.implicitHeight + 2 * contentMargins + 60

	property bool whenInvalid: false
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
			id: entry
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
					readonly property string widgetPart: "entry"
					readonly property real defaultSize: root.configuredTextSize()
					readonly property color defaultColor: Config._.style.widget.fg
					anchors.fill: parent
					anchors.margins: Config._.style.widget.margins
					color: root.partColor(widgetPart, defaultColor)
					font.family: Config._.font.family
					font.pointSize: root.partSize(widgetPart, defaultSize)
					selectByMouse: true
					onAccepted: root.addEvent()

					PartOutline {
						widget: root
						part: titleInput.widgetPart
					}

					Text {
						visible: titleInput.text.length === 0
						uiText: "Event title…"
						color: titleInput.color
						font.italic: true
						font.family: Config._.font.family
						font.pointSize: Math.max(1, titleInput.font.pointSize)
					}
				}
			}

			Rectangle {
				Layout.preferredWidth: Math.min(whenPlaceholder.implicitWidth + Config._.style.widget.margins * 2 + 2, root.contentItem.width * 0.6)
				implicitHeight: whenInput.implicitHeight + Config._.style.widget.margins * 2
				radius: Config._.style.widget.radius
				color: Config._.style.widget.bg
				border.color: root.whenInvalid ? Config._.style.widget.accent : Config._.style.widget.outline
				border.width: Config._.style.widget.border

				TextInput {
					id: whenInput
					readonly property string widgetPart: "entry"
					readonly property real defaultSize: root.configuredTextSize()
					readonly property color defaultColor: Config._.style.widget.fg
					anchors.fill: parent
					anchors.margins: Config._.style.widget.margins
					color: root.partColor(widgetPart, defaultColor)
					font.family: Config._.font.family
					font.pointSize: root.partSize(widgetPart, defaultSize)
					selectByMouse: true
					onTextChanged: root.whenInvalid = false
					onAccepted: root.addEvent()

					PartOutline {
						widget: root
						part: whenInput.widgetPart
					}

					Text {
						id: whenPlaceholder
						visible: whenInput.text.length === 0
						text: "YYYY-MM-DD HH:MM"
						color: whenInput.color
						font.italic: true
						font.family: Config._.font.family
						font.pointSize: Math.max(1, whenInput.font.pointSize - 2)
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
			id: events
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			interactive: contentHeight > height
			spacing: 2
			model: root.sortedEvents

			WidgetText {
				widget: root
				widgetPart: "titles"
				parent: events
				anchors.centerIn: parent
				visible: root.sortedEvents.length === 0
				uiText: qsTr("No events")
			}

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

						WidgetText {
							widget: root
							widgetPart: "titles"
							Layout.fillWidth: true
							text: eventRow.modelData.title
							textFormat: Text.PlainText
							elide: Text.ElideRight
						}
						WidgetText {
							widget: root
							widgetPart: "dates"
							defaultSize: root.configuredTextSize() - 2
							Layout.fillWidth: true
							text: Config.formatDateTime(new Date(eventRow.modelData.when), Locale.ShortFormat)
							elide: Text.ElideRight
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
							onClicked: Config.widgetHistory.deleteEvent(eventRow.modelData.id)
						}
					}
				}
			}
		}
	}
}
