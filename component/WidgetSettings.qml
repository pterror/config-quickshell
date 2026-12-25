import QtQuick
import QtQuick.Layouts
import qs
import qs.component as UI

ColumnLayout {
	id: root
	property var settings: ({})
	required property var fields
	property Item dropdownSurface: null
	signal settingChanged(string key, var value)
	signal settingPreviewed(string key, var value)
	spacing: Config._.style.panel.margins

	Repeater {
		model: root.fields

		ColumnLayout {
			id: field
			required property var modelData
			readonly property var value: root.settings[modelData.key] ?? modelData.defaultValue
			Layout.fillWidth: true
			visible: modelData.visible ?? true
			spacing: Config._.style.widget.margins

			RowLayout {
				Layout.fillWidth: true

				UI.Text {
					Layout.fillWidth: true
					Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
					text: field.modelData.label
					textFormat: Text.PlainText
					wrapMode: Text.WordWrap
				}

				UI.Switch {
					visible: field.modelData.type === "toggle"
					checkable: false
					checked: field.value === true
					Accessible.name: field.modelData.label
					onClicked: root.settingChanged(field.modelData.key, !checked)
				}
			}

			UI.ComboBox {
				id: chooser
				Layout.fillWidth: true
				visible: !!field.modelData.choices
				model: field.modelData.choices ?? []
				textRole: "label"
				valueRole: "value"
				currentIndex: count ? Math.max(0, indexOfValue(field.value ?? "")) : -1
				Accessible.name: field.modelData.label
				onActivated: root.settingChanged(field.modelData.key, currentValue)

				Connections {
					target: chooser.popup
					function onVisibleChanged() {
						if (chooser.popup.visible) root.dropdownSurface = chooser.popup.background
						else if (root.dropdownSurface === chooser.popup.background) root.dropdownSurface = null
					}
				}
			}

			UI.LauncherField {
				Layout.fillWidth: true
				visible: !field.modelData.choices && field.modelData.type !== "toggle"
				text: field.value ?? ""
				placeholderText: field.modelData.placeholder ?? ""
				Accessible.name: field.modelData.label
				validator: RegularExpressionValidator {
					regularExpression: field.modelData.type === "color" ? /#(?:[\da-fA-F]{6}|[\da-fA-F]{8})|/
						: field.modelData.type === "size" ? /(?:[6-9]|[1-4]\d|50)?/ : /.*/
				}
				function settingValue(value) {
					return value && field.modelData.type === "size" ? Number(value) : value
				}

				onTextEdited: if (acceptableInput) root.settingPreviewed(field.modelData.key, settingValue(text))
				onEditingFinished: if (acceptableInput) root.settingChanged(field.modelData.key, settingValue(text.trim()))
			}
		}
	}
}
