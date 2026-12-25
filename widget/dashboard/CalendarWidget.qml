import QtQuick
import QtQuick.Layouts
import qs.io
import qs.component
import qs

// Monthly calendar. Navigate months with the arrow buttons; today (real, not the
// viewed month) is highlighted whenever it falls within the visible grid. Clicking the
// name of another month returns to the current one.
DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 260
	preferredContentHeight: Math.max(260, content.implicitHeight + 2 * contentMargins)
	minimumContentWidth: Math.max(160, Math.max(heading.implicitWidth, weekdays.implicitWidth, days.implicitWidth) + 2 * contentMargins)
	minimumContentHeight: content.implicitHeight + 2 * contentMargins

	// first-of-month anchor for the currently viewed month
	property date viewDate: currentMonth
	readonly property date currentMonth: new Date(Time.time.getFullYear(), Time.time.getMonth(), 1)
	readonly property bool viewsToday: Number(viewDate) === Number(currentMonth)
	readonly property date today: Time.time

	function prevMonth() { viewDate = new Date(viewDate.getFullYear(), viewDate.getMonth() - 1, 1) }
	function nextMonth() { viewDate = new Date(viewDate.getFullYear(), viewDate.getMonth() + 1, 1) }

	function daysInMonth(year: int, month: int): int {
		return new Date(year, month + 1, 0).getDate()
	}

	// 0 for Sunday
	readonly property int firstWeekday: Config.dateLocale.firstDayOfWeek % 7
	readonly property int leadingBlanks: (viewDate.getDay() - firstWeekday + 7) % 7
	readonly property int monthLength: daysInMonth(viewDate.getFullYear(), viewDate.getMonth())

	ColumnLayout {
		id: content
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		RowLayout {
			id: heading
			Layout.fillWidth: true

			Text {
				text: "‹"
				color: prevArea.containsMouse ? Config._.style.panel.accent : Config._.style.panel.fg
				font.family: Config._.font.family
				font.pointSize: root.configuredTextSize() + 4
				MouseArea {
					id: prevArea
					anchors.fill: parent
					anchors.margins: -4
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: root.prevMonth()
				}
			}

			WidgetText {
				widget: root
				widgetPart: "month"
				defaultColor: Config._.style.panel.fg
				Layout.fillWidth: true
				horizontalAlignment: Text.AlignHCenter
				text: Config.dateLocale.standaloneMonthName(root.viewDate.getMonth()) + " " + root.viewDate.getFullYear()
				font.bold: true

				MouseArea {
					anchors.fill: parent
					enabled: !root.viewsToday
					cursorShape: Qt.PointingHandCursor
					Accessible.role: Accessible.Button
					Accessible.name: qsTr("Go to the current month")
					onClicked: root.viewDate = Qt.binding(() => root.currentMonth)
				}
			}

			Text {
				text: "›"
				color: nextArea.containsMouse ? Config._.style.panel.accent : Config._.style.panel.fg
				font.family: Config._.font.family
				font.pointSize: root.configuredTextSize() + 4
				MouseArea {
					id: nextArea
					anchors.fill: parent
					anchors.margins: -4
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: root.nextMonth()
				}
			}
		}

		GridLayout {
			id: weekdays
			Layout.fillWidth: true
			columns: 7
			uniformCellWidths: true
			columnSpacing: 2
			rowSpacing: 2

			Repeater {
				model: 7
				WidgetText {
					required property int index
					widget: root
					widgetPart: "weekdays"
					defaultSize: root.configuredTextSize() - 1
					defaultColor: Config._.style.panel.accent
					Layout.fillWidth: true
					horizontalAlignment: Text.AlignHCenter
					text: Config.dateLocale.standaloneDayName((index + root.firstWeekday) % 7, Locale.NarrowFormat)
					font.bold: true
				}
			}
		}

		GridLayout {
			id: days
			Layout.fillWidth: true
			Layout.fillHeight: true
			columns: 7
			uniformCellWidths: true
			columnSpacing: 2
			rowSpacing: 2

			Repeater {
				model: 42

				Rectangle {
					id: cell
					required property int index
					property int dayNumber: index - root.leadingBlanks + 1
					property bool inMonth: dayNumber >= 1 && dayNumber <= root.monthLength
					property bool isToday: inMonth
						&& root.viewDate.getFullYear() === root.today.getFullYear()
						&& root.viewDate.getMonth() === root.today.getMonth()
						&& dayNumber === root.today.getDate()

					Layout.fillWidth: true
					Layout.fillHeight: true
					implicitWidth: label.implicitWidth
					implicitHeight: label.implicitHeight
					radius: Config._.style.widget.radius
					color: isToday ? Config._.style.panel.hoverBg : "transparent"
					border.color: Config._.style.panel.accent
					border.width: isToday ? 2 : 0

					WidgetText {
						id: label
						widget: root
						widgetPart: "days"
						defaultSize: root.configuredTextSize() - 1
						defaultColor: Config._.style.panel.fg
						anchors.centerIn: parent
						// Hide the number, not the cell: GridLayout closes the gap of a hidden item.
						visible: cell.inMonth
						text: cell.dayNumber
						font.bold: cell.isToday
					}
				}
			}
		}
	}
}
