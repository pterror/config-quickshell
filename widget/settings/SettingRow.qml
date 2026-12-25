import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Templates as T
import qs
import qs.component as UI

// One setting: its label, whether the user chose it, a way back to the default, and its control.
ColumnLayout {
	id: root

	required property string settingId
	required property SettingsCatalog catalog
	required property var theme
	// The row's own width can't decide its layout, since its controls hold it open.
	required property real availableWidth
	// Whether the color picker is open below this row.
	property bool expanded: false
	signal expandRequested()
	// Reports whether a change reached config.json.
	signal saved(bool success)

	readonly property var row: catalog.rows[settingId] ?? ({ label: "", type: "", paths: [] })
	readonly property var paths: row.paths ?? [row.path]
	readonly property var value: row.read ? row.read() : row.path ? Config.get(row.path) : undefined
	readonly property bool chosen: paths.some(path => Config.isChosen(path))
	readonly property bool usable: !row.needs || Config.get(row.needs) === true
	readonly property var source: chosen || !row.path ? null : catalog.source(row.path)
	readonly property var followers: row.type === "color" ? catalog.followers(row.path) : []
	readonly property bool narrow: availableWidth < 520
	// Whether the control goes below the label.
	readonly property bool stacked: narrow && row.type !== "toggle" && !(row.type === "color" && availableWidth >= 400)

	// A change that isn't saved yet.
	property var _pending: null

	spacing: theme.widget.margins

	function changes(value: var): var { return row.write ? row.write(value) : { [row.path]: value } }

	function save(value: var) {
		saveDelay.stop()
		_pending = null
		saved(Config.setAll(changes(value)))
	}

	// Shows a value that is still changing, and saves it once it stops.
	function preview(value: var) {
		if (row.path) Config.preview(row.path, value)
		saveSoon(value)
	}

	function saveSoon(value: var) {
		_pending = { value }
		saveDelay.restart()
	}

	function saveNow() { if (_pending) save(_pending.value) }

	function reset() {
		saveDelay.stop()
		_pending = null
		saved(Config.resetAll(paths))
	}

	Component.onDestruction: {
		control.item?.commit?.()
		saveNow()
	}

	Timer {
		id: saveDelay
		interval: 400
		onTriggered: {
			if (control.item?.dragging || picker.pressed) restart()
			else root.saveNow()
		}
	}

	component Label: UI.Text {
		Layout.fillWidth: true
		Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
		horizontalAlignment: Text.AlignLeft
		textFormat: Text.PlainText
		wrapMode: Text.Wrap
		theme: root.theme
	}

	component Hint: Label {
		font.pointSize: Math.max(7, root.theme.widget.fontSize - 2)
		opacity: 0.85
	}

	// Keeps its space, so that nothing moves under the pointer when the first change is made.
	component ResetButton: UI.PanelButton {
		theme: root.theme
		opacity: root.chosen ? 1 : 0
		enabled: root.chosen
		text: qsTr("Reset")
		Accessible.name: qsTr("Reset %1 to its default").arg(root.row.label)
		onClicked: {
			// The button is about to be disabled, which would drop the keyboard focus.
			if (visualFocus) nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
			root.reset()
		}
	}

	GridLayout {
		Layout.fillWidth: true
		columns: root.stacked ? 1 : 2
		columnSpacing: root.theme.panel.margins * 2
		rowSpacing: root.theme.widget.margins

		ColumnLayout {
			Layout.fillWidth: true
			Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
			spacing: 2

			RowLayout {
				spacing: root.theme.panel.margins

				Rectangle {
					visible: root.chosen
					implicitWidth: 8
					implicitHeight: 8
					radius: 4
					color: root.theme.accentFg
				}

				Label {
					Layout.maximumWidth: Math.ceil(implicitWidth)
					text: root.row.label
					opacity: root.usable ? 1 : 0.6
				}

				Item { Layout.fillWidth: true }

				ResetButton { visible: root.stacked }
			}

			Hint {
				visible: text !== ""
				text: root.row.help ?? ""
			}

			Hint {
				visible: !!root.source
				text: root.source ? qsTr("Follows %1").arg(root.source.group.title && !root.source.group.palette
					? qsTr("%1 › %2").arg(root.source.group.title).arg(root.source.label) : root.source.label) : ""
			}

			Hint {
				visible: !!root.row.link
				text: root.row.link?.label ?? ""
				color: root.theme.accentFg
				font.underline: true
				activeFocusOnTab: true
				Layout.fillWidth: false
				Accessible.role: Accessible.Link
				Accessible.name: text
				Accessible.onPressAction: open()
				Keys.onReturnPressed: open()
				Keys.onSpacePressed: open()
				function open() { Qt.openUrlExternally(root.row.link.url) }

				TapHandler { onTapped: parent.open() }
				HoverHandler { cursorShape: Qt.PointingHandCursor }
				Rectangle {
					anchors.fill: parent
					anchors.margins: -2
					visible: parent.activeFocus
					color: "transparent"
					border.color: root.theme.glass.borderHover
				}
			}

			Flow {
				Layout.fillWidth: true
				visible: root.followers.length > 0
				spacing: 4

				Hint {
					text: qsTr("Carries through to")
				}

				Repeater {
					model: root.followers.map(row => row.id)

					UI.ColorSwatch {
						id: follower
						required property string modelData
						readonly property var row: root.catalog.rows[modelData]
						implicitWidth: 18
						implicitHeight: 18
						swatchColor: Config.get(modelData)
						outline: root.theme.widget.outline

						HoverHandler { id: hover }
						QQC.ToolTip {
							id: tip
							visible: hover.hovered
							delay: 300
							popupType: QQC.Popup.Item
							text: qsTr("%1 › %2").arg(follower.row?.group.title ?? "").arg(follower.row?.label ?? "")
							contentItem: UI.Text { text: tip.text; theme: root.theme }
							background: Rectangle {
								radius: root.theme.widget.radius
								color: root.theme.panel.bg
								border.color: root.theme.widget.outline
							}
						}
					}
				}
			}
		}

		RowLayout {
			Layout.alignment: root.stacked ? Qt.AlignLeft : Qt.AlignRight | Qt.AlignVCenter
			Layout.fillWidth: root.stacked
			spacing: root.theme.panel.margins

			ResetButton { visible: !root.stacked }

			Loader {
				id: control
				Layout.fillWidth: root.stacked
				Layout.preferredWidth: Layout.fillWidth ? -1 : ["toggle", "color"].includes(root.row.type) ? implicitWidth : 280
				enabled: root.usable
				opacity: root.usable ? 1 : 0.5
				sourceComponent: ({
					toggle: toggleControl, text: textControl, secret: textControl, number: numberControl,
					optionalNumber: optionalNumberControl, choice: choiceControl, font: fontControl,
					color: colorControl, path: pathControl, folders: foldersControl, patterns: patternsControl,
				})[root.row.type] ?? null
			}
		}
	}

	UI.ColorPicker {
		id: picker
		visible: root.expanded && root.row.type === "color"
		Layout.fillWidth: true
		Layout.maximumWidth: 420
		Layout.alignment: root.narrow ? Qt.AlignLeft : Qt.AlignRight
		Layout.bottomMargin: root.theme.panel.margins
		theme: root.theme
		color: root.row.type === "color" ? root.value : "#ffffff"
		// Taken once, so that the swatches stay put while the palette changes.
		onVisibleChanged: if (visible) swatches = root.catalog.palette
		onEdited: value => root.preview(value)
		onEditingFinished: root.saveNow()
		Keys.onEscapePressed: {
			root.expandRequested()
			control.item.forceActiveFocus(Qt.TabFocusReason)
		}
	}

	Component {
		id: toggleControl
		UI.Switch {
			theme: root.theme
			checkable: false
			checked: root.value === true
			Accessible.name: root.row.label
			Accessible.description: root.row.help ?? ""
			onClicked: root.save(!checked)
			Keys.onReturnPressed: click()
		}
	}

	Component {
		id: textControl
		UI.LauncherField {
			theme: root.theme
			text: root.value ?? ""
			placeholderText: root.row.placeholder ?? ""
			echoMode: root.row.type === "secret" ? TextInput.Password : TextInput.Normal
			Accessible.name: root.row.label
			Accessible.description: root.row.help ?? ""
			onTextEdited: root.saveSoon(text.trim())
			onEditingFinished: root.saveNow()
		}
	}

	Component {
		id: numberControl
		RowLayout {
			readonly property bool dragging: slider.pressed
			spacing: root.theme.widget.margins

			UI.BarSlider {
				id: slider
				Layout.fillWidth: true
				Layout.minimumWidth: 40
				visible: root.row.slider !== false
				wheelEnabled: false
				from: root.row.from
				to: root.row.to
				stepSize: root.row.step
				snapMode: T.Slider.SnapAlways
				value: root.value ?? 0
				trackColor: root.theme.primaryBg
				fillColor: root.theme.primaryHoverBg
				focusColor: root.theme.glass.borderHover
				Accessible.name: root.row.label
				Accessible.description: root.row.help ?? ""
				onMoved: root.preview(Number(value.toFixed(root.row.decimals ?? 0)))
				onPressedChanged: if (!pressed) root.saveNow()
			}

			UI.SpinBox {
				theme: root.theme
				Layout.fillWidth: !slider.visible
				Layout.preferredWidth: 84
				minimum: root.row.from
				maximum: root.row.to
				step: root.row.step
				decimals: root.row.decimals ?? 0
				number: root.value ?? 0
				Accessible.name: root.row.label
				onNumberModified: number => root.preview(number)
			}

			UI.Text {
				Layout.preferredWidth: slider.visible ? 30 : -1
				visible: !!root.row.unit || slider.visible
				horizontalAlignment: Text.AlignLeft
				text: root.row.unit ?? ""
				theme: root.theme
			}
		}
	}

	Component {
		id: optionalNumberControl
		RowLayout {
			readonly property bool on: root.value !== root.row.off && root.value !== undefined
			spacing: root.theme.panel.margins

			UI.Text {
				Layout.fillWidth: true
				horizontalAlignment: root.narrow ? Text.AlignLeft : Text.AlignRight
				text: root.row.switchLabel
				wrapMode: Text.Wrap
				theme: root.theme
			}

			UI.Switch {
				theme: root.theme
				checkable: false
				checked: parent.on
				Accessible.name: qsTr("%1: %2").arg(root.row.label).arg(root.row.switchLabel)
				onClicked: root.save(checked ? root.row.off : root.row.on)
				Keys.onReturnPressed: click()
			}

			UI.SpinBox {
				theme: root.theme
				visible: parent.on
				Layout.preferredWidth: 92
				minimum: root.row.from
				maximum: root.row.to
				step: root.row.step
				number: parent.on ? root.value : root.row.on
				Accessible.name: root.row.label
				onNumberModified: number => root.preview(number)
			}

			UI.Text {
				visible: parent.on && !!root.row.unit
				text: root.row.unit ?? ""
				theme: root.theme
			}
		}
	}

	Component {
		id: choiceControl
		UI.ComboBox {
			readonly property var choices: {
				const choices = typeof root.row.choices === "string" ? root.catalog[root.row.choices] : root.row.choices
				if (choices.some(choice => choice.value === root.value)) return choices
				return [{ label: qsTr("%1 (not found)").arg(root.value), value: root.value }].concat(choices)
			}
			theme: root.theme
			wheelEnabled: false
			model: choices
			textRole: "label"
			valueRole: "value"
			currentIndex: choices.findIndex(choice => choice.value === root.value)
			Accessible.name: root.row.label
			Accessible.description: root.row.help ?? ""
			onActivated: index => root.save(choices[index].value)
		}
	}

	Component {
		id: fontControl
		UI.FontPicker {
			theme: root.theme
			family: root.value ?? ""
			Accessible.name: qsTr("%1: %2").arg(root.row.label).arg(family)
			onPicked: family => root.save(family)
		}
	}

	Component {
		id: colorControl
		QQC.AbstractButton {
			id: colorButton
			implicitWidth: 132
			implicitHeight: 36
			hoverEnabled: true
			Accessible.name: qsTr("%1: %2").arg(root.row.label).arg(String(root.value))
			Accessible.description: root.expanded ? qsTr("Closes the color picker") : qsTr("Opens the color picker")
			onClicked: root.expandRequested()
			Keys.onReturnPressed: click()

			contentItem: RowLayout {
				spacing: root.theme.panel.margins

				UI.ColorSwatch {
					Layout.leftMargin: root.theme.widget.margins
					swatchColor: root.value ?? "transparent"
					outline: root.theme.widget.outline
				}

				UI.Text {
					Layout.fillWidth: true
					horizontalAlignment: Text.AlignLeft
					text: String(root.value ?? "")
					elide: Text.ElideRight
					theme: root.theme
				}
			}

			background: Rectangle {
				radius: root.theme.widget.radius
				color: root.theme.primaryBg
				border.width: root.theme.widget.border
				border.color: colorButton.activeFocus || colorButton.hovered || root.expanded
					? root.theme.glass.borderHover : root.theme.widget.outline
			}
		}
	}

	Component {
		id: pathControl
		UI.PathField {
			theme: root.theme
			label: root.row.label
			path: String(root.value ?? "")
			folder: root.row.folder ?? false
			asUrl: root.row.asUrl ?? false
			nameFilters: root.row.filters ?? []
			placeholderText: root.row.placeholder ?? ""
			onPicked: path => root.save(path)
		}
	}

	Component {
		id: foldersControl
		ColumnLayout {
			spacing: root.theme.widget.margins

			QQC.TextArea {
				id: area
				Layout.fillWidth: true
				Layout.preferredHeight: Math.max(60, contentHeight + topPadding + bottomPadding)
				text: root.value ?? ""
				Accessible.name: root.row.label
				Accessible.description: root.row.help ?? ""
				selectByMouse: true
				wrapMode: TextEdit.WrapAnywhere
				color: root.theme.widget.fg
				font.family: Config._.font.family
				font.pointSize: root.theme.widget.fontSize
				selectionColor: root.theme.textSelection.bg
				selectedTextColor: root.theme.widget.fg
				onTextChanged: if (activeFocus) root.saveSoon(text.trim())
				onActiveFocusChanged: if (!activeFocus) root.saveNow()
				Keys.onTabPressed: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
				Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)

				background: Rectangle {
					radius: root.theme.widget.radius
					color: root.theme.primaryBg
					border.color: area.activeFocus ? root.theme.glass.borderHover : root.theme.widget.outline
					border.width: root.theme.widget.border
				}
			}

			UI.BrowseButton {
				theme: root.theme
				folder: true
				text: qsTr("Add a folder…")
				onPicked: path => root.save([area.text.trim(), path].filter(Boolean).join("\n"))
			}
		}
	}

	Component {
		id: patternsControl
		UI.LauncherField {
			// Without any pattern no file would match.
			function commit() {
				const patterns = text.split(",").map(pattern => pattern.trim()).filter(Boolean)
				if (patterns.join() !== Array.from(root.value).join()) root.save(patterns.length ? patterns : ["*"])
				text = Array.from(root.value).join(", ")
			}
			readonly property string shown: Array.from(root.value ?? []).join(", ")
			theme: root.theme
			onShownChanged: text = shown
			Component.onCompleted: text = shown
			Accessible.name: root.row.label
			Accessible.description: root.row.help ?? ""
			onEditingFinished: commit()
		}
	}
}
