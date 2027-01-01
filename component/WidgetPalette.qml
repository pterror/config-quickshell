import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import "../library/Widgets.mjs" as Widgets
import qs
import qs.component as UI

Item {
	id: root

	implicitWidth: 420
	implicitHeight: contentHeight
	readonly property real contentHeight: search.implicitHeight + column.spacing + results.implicitHeight
	property string hostInstanceId: ""
	property bool revealOverlayOnAdd: true
	property list<string> excludedWidgetTypes: []
	property ShellScreen placementScreen
	property var reservedArea: null
	property real hostX: NaN
	property real hostY: NaN
	property real hostWidth: NaN

	readonly property var availableWidgets: {
		const words = search.text.trim().toLowerCase().split(/\s+/)
		return Object.entries(Config.widgetRegistry)
			.filter(([type, definition]) => {
				const terms = (definition.label + " " + Config.speak(definition.label) + " " + (definition.keywords ?? "")).toLowerCase()
				return !definition.internal && !definition.retired && !root.excludedWidgetTypes.includes(type)
					&& words.every(word => terms.includes(word))
			})
			.sort((a, b) => a[1].label.localeCompare(b[1].label))
	}

	function focusSearch() {
		search.forceActiveFocus()
	}

	function addWidget(widgetType) {
		const host = hostInstanceId ? Config.widgetInstance(hostInstanceId) : null
		const options = {
			screen: placementScreen,
			reservedArea: reservedArea,
			visible: revealOverlayOnAdd || Config._.widgets.visible,
		}
		if (host || Number.isFinite(hostX)) {
			options.x = (Number.isFinite(hostX) ? hostX : host?.x ?? 16)
				+ (Number.isFinite(hostWidth) ? hostWidth : host?.width ?? implicitWidth) + 16
			options.y = Number.isFinite(hostY) ? hostY : host?.y ?? 16
		}
		Widgets.openWidget(Config, widgetType, options)
	}

	ColumnLayout {
		id: column
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		LauncherField {
			id: search
			Layout.fillWidth: true
			placeholderText: Config.speak(qsTr("Search widgets"))
			Accessible.name: placeholderText
			onTextChanged: flick.contentY = 0
			onAccepted: if (root.availableWidgets.length === 1) root.addWidget(root.availableWidgets[0][0])
		}

		Flickable {
			id: flick
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			contentWidth: width
			contentHeight: results.implicitHeight
			boundsBehavior: Flickable.StopAtBounds
			QQC.ScrollBar.vertical: QQC.ScrollBar {}

			ColumnLayout {
				id: results
				width: flick.width
				spacing: Config._.style.widget.margins

				GridLayout {
					Layout.fillWidth: true
					columns: 2
					uniformCellWidths: true
					columnSpacing: Config._.style.widget.margins
					rowSpacing: Config._.style.widget.margins

					Repeater {
						model: root.availableWidgets

						QQC.Button {
							id: addButton
							required property var modelData
							Layout.fillWidth: true
							Layout.minimumWidth: 0
							text: modelData[1].label
							scale: pressed && !Config._.reducedMotion ? Config._.style.button.pressedScale : 1

							Behavior on scale {
								enabled: !Config._.reducedMotion
								NumberAnimation { duration: Config._.style.button.animationDuration; easing.type: Easing.OutCubic }
							}

							onClicked: root.addWidget(modelData[0])

							contentItem: UI.Text {
								uiText: addButton.text
								color: Config._.style.widget.fg
								font.family: Config._.font.family
								font.pointSize: Config._.style.widget.fontSize
								horizontalAlignment: Text.AlignHCenter
								verticalAlignment: Text.AlignVCenter
								elide: Text.ElideRight
							}

							background: Rectangle {
								radius: Config._.style.widget.radius
								color: addButton.hovered || addButton.activeFocus
									? Config._.style.widget.hoverBg : Config._.style.widget.bg
								border.color: Config._.style.widget.outline
								border.width: Config._.style.widget.border

								Behavior on color {
									enabled: !Config._.reducedMotion
									ColorAnimation { duration: Config._.style.button.animationDuration }
								}
							}
						}
					}
				}

				UI.Text {
					visible: root.availableWidgets.length === 0
					Layout.fillWidth: true
					uiText: qsTr("No matching widgets")
					color: Config._.style.widget.fg
					horizontalAlignment: Text.AlignHCenter
				}
			}
		}
	}
}
