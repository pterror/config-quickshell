import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs
import qs.component
import qs.io
import "../library/Holidays.mjs" as Holidays

Rectangle {
	id: root
	color: "transparent"
	readonly property int margin: Config._.style.panel.margins
	readonly property string today: Qt.formatDate(Time.time, "yyyy-MM-dd")
	readonly property int year: Time.time.getFullYear()
	implicitWidth: content.implicitWidth + 2 * margin
	implicitHeight: content.implicitHeight + 2 * margin

	readonly property string holidayGreetings: Config._.greeter.holidays
		.filter(holiday => {
			const date = Holidays.dateFor(holiday?.date, root.year)
			return date === root.today || date === root.today.slice(5)
		})
		.map(holiday => Config.speak(holiday.message, holiday[Config.speechStyle]))
		.filter(Boolean)
		.join("\n")

	ColumnLayout {
		id: content
		anchors.fill: parent
		anchors.margins: root.margin
		spacing: 8

		Text {
			font.pointSize: 64
			color: Config._.style.greeter.fg
			function n(n) { return String(n).padStart(2, "0") }
			text: n(Time.time.getHours()) + ":" + n(Time.time.getMinutes())
		}
		Text {
			font.pointSize: 12
			color: Config._.style.greeter.fg
			text: Config.formatDate(Time.time, "dddd, MMMM d")
		}
		Text {
			Layout.maximumWidth: root.parent.width * 0.8
			wrapMode: Text.Wrap
			readonly property string period: Time.time.getHours() < 12 ? "morning"
				: Time.time.getHours() < 18 ? "afternoon" : "evening"
			font.pointSize: 16
			color: Config._.style.greeter.fg
			textFormat: Text.PlainText
			uiText: "Good " + period + ", " + Config._.name + "."
		}
		Text {
			Layout.alignment: Qt.AlignHCenter
			Layout.maximumWidth: root.parent.width * 0.8
			visible: text.length > 0
			font.pointSize: 20
			color: Config._.style.greeter.fg
			textFormat: Text.PlainText
			horizontalAlignment: Text.AlignHCenter
			wrapMode: Text.Wrap
			text: root.holidayGreetings
		}
	}
}
