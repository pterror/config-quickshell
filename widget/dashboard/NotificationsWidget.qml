import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import qs.io
import qs.component
import qs

// The notification history, grouped by app with the most recent app first. Clicking an entry
// shows its whole body.
DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 320
	preferredContentHeight: 360
	minimumContentWidth: 220
	minimumContentHeight: 160

	readonly property int smallTextSize: Math.max(6, configuredTextSize() - 2)
	property real expandedId: 0

	readonly property var rowsByKey: {
		const groups = new Map()
		for (const entry of NotificationStore.entries) {
			const app = NotificationStore.nameOf(entry)
			if (!groups.has(app)) groups.set(app, [])
			groups.get(app).push(entry)
		}
		const rows = new Map()
		for (const [app, entries] of groups) {
			rows.set(`app ${app}`, { app, count: entries.length, latest: entries[0] })
			for (const entry of entries) rows.set(`entry ${entry.id}`, { entry })
		}
		return rows
	}

	function formatWhen(ms: real): string {
		const when = new Date(ms)
		return when.toDateString() === Time.time.toDateString()
			? Config.formatTime(when, Locale.ShortFormat) : Config.formatDateTime(when, Locale.ShortFormat)
	}

	component ClearButton: HoverIcon {
		Layout.preferredWidth: size
		Layout.preferredHeight: size
		source: Config.iconUrl("flat/close.svg")
		size: 20
		maxSize: 10
		Accessible.name: toolTip
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: Config._.style.panel.margins

		RowLayout {
			Layout.fillWidth: true
			spacing: Config._.style.panel.margins

			Switch {
				id: doNotDisturb
				Accessible.name: label.text
				checked: NotificationStore.doNotDisturb
				onToggled: {
					NotificationStore.setDoNotDisturb(checked)
					checked = Qt.binding(() => NotificationStore.doNotDisturb)
				}
			}

			WidgetText {
				id: label
				widget: root
				widgetPart: "label"
				Layout.fillWidth: true
				uiText: qsTr("Do not disturb")
				elide: Text.ElideRight

				TapHandler { onTapped: NotificationStore.setDoNotDisturb(!NotificationStore.doNotDisturb) }
			}

			PanelButton {
				visible: NotificationStore.entries.length > 0
				text: qsTr("Clear all")
				onClicked: NotificationStore.removeAll()
			}
		}

		ListView {
			id: list
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			spacing: 2
			boundsBehavior: Flickable.StopAtBounds
			model: ScriptModel { values: Array.from(root.rowsByKey.keys()) }
			QQC.ScrollBar.vertical: QQC.ScrollBar { palette.mid: Config._.style.primaryFg }

			WidgetText {
				widget: root
				widgetPart: "summaries"
				anchors.centerIn: parent
				visible: list.count === 0
				uiText: qsTr("No notifications")
			}

			delegate: Loader {
				id: row
				required property string modelData
				// Kept while the row is on its way out.
				property var content: null
				readonly property var current: root.rowsByKey.get(modelData)
				onCurrentChanged: if (current) content = current
				Component.onCompleted: content = current

				width: ListView.view.width
				sourceComponent: !content ? null : content.entry ? entryComponent : appComponent
			}
		}
	}

	Component {
		id: appComponent

		RowLayout {
			readonly property var group: parent.content
			spacing: Config._.style.widget.margins * 2

			NotificationIcon {
				size: Config._.style.trayStatus.iconSize
				source: NotificationStore.iconOf(group.latest)
			}

			WidgetText {
				widget: root
				widgetPart: "apps"
				defaultSize: root.smallTextSize
				Layout.fillWidth: true
				text: group.count > 1 ? qsTr("%2 (%1)").arg(group.count).arg(group.app) : group.app
				textFormat: Text.PlainText
				elide: Text.ElideRight
			}

			ClearButton {
				Layout.rightMargin: 6
				toolTip: Config.speak(qsTr("Clear app"))
				onClicked: NotificationStore.removeApp(group.app)
			}
		}
	}

	Component {
		id: entryComponent

		Rectangle {
			id: card
			readonly property var entry: parent.content.entry
			readonly property bool expanded: root.expandedId === entry.id

			implicitHeight: details.implicitHeight + 12
			radius: Config._.style.widget.radius
			color: Config._.style.widget.bg

			MouseArea {
				anchors.fill: parent
				onClicked: root.expandedId = card.expanded ? 0 : card.entry.id
			}

			RowLayout {
				id: details
				anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
				spacing: 6

				NotificationIcon {
					Layout.alignment: Qt.AlignTop
					size: Config._.style.icon.size
					source: card.entry.image
				}

				ColumnLayout {
					Layout.fillWidth: true
					spacing: 0

					RowLayout {
						Layout.fillWidth: true
						spacing: 6

						WidgetText {
							widget: root
							widgetPart: "summaries"
							Layout.fillWidth: true
							text: card.entry.summary
							textFormat: Text.PlainText
							font.bold: true
							elide: Text.ElideRight
							wrapMode: Text.Wrap
							maximumLineCount: card.expanded ? 10 : 1
						}

						WidgetText {
							widget: root
							widgetPart: "times"
							defaultSize: root.smallTextSize
							text: root.formatWhen(card.entry.time)
						}

						ClearButton {
							toolTip: Config.speak(qsTr("Clear"))
							onClicked: NotificationStore.removeEntry(card.entry.id)
						}
					}

					NotificationBody {
						id: body
						readonly property string widgetPart: "bodies"
						readonly property real defaultSize: root.configuredTextSize()
						readonly property color defaultColor: Config._.style.widget.fg
						Layout.fillWidth: true
						visible: text !== ""
						body: card.entry.body
						color: root.partColor(widgetPart, defaultColor)
						font.pointSize: root.partSize(widgetPart, defaultSize)
						maximumLineCount: card.expanded ? 200 : 2

						PartOutline {
							widget: root
							part: body.widgetPart
						}
					}
				}
			}
		}
	}
}
