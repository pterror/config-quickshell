import QtQuick
import QtQuick.Layouts
import qs
import qs.component as UI

// Sets the color and size of a widget's selected parts, or of the whole widget if none are.
PanelSurface {
	id: root

	required property var widget
	property var parts: []
	property bool pickerOpen: false
	// A color from the picker that is shown but not saved yet, as { color, save }, or null.
	property var _pending: null
	// Which color to set while the whole widget is selected.
	property bool background: !(widget?.customizeText ?? false)

	readonly property var part: parts.length ? widget?.partItems().find(item => item.widgetPart === parts[0]) ?? null : null
	readonly property bool settingBackground: !parts.length && background
	readonly property bool hasColor: parts.length ? !!part && part.defaultColor !== undefined
		: !!widget && (widget.customizeText || widget.customizeAppearance)
	readonly property bool hasSize: parts.length ? !!part && part.defaultSize !== undefined : !background && !!widget?.customizeText
	// What the user chose, as saved.
	readonly property var chosen: {
		if (!widget) return {}
		if (parts.length) return widget.partStyle(parts[0])
		return background ? { color: widget.settings.panelColor }
			: { color: widget.settings.textColor, size: widget.settings.textSize }
	}
	readonly property color shownColor: {
		if (!widget) return "transparent"
		if (part) return widget.partColor(parts[0], part.defaultColor ?? "transparent")
		return background ? widget.configuredColor("panelColor", Config._.style.dashboard.bg)
			: widget.configuredColor("textColor", Config._.style.widget.fg)
	}
	readonly property real shownSize: {
		if (!widget) return 0
		const size = part ? widget.partSize(parts[0], part.defaultSize ?? 0) : widget.configuredTextSize()
		return Math.round(size * widget.savedScale * 10) / 10
	}
	// Names of theme settings, so that the widget follows the theme.
	readonly property var swatches: {
		const seen = []
		return (settingBackground
			? ["style.primaryBg", "style.secondaryBg", "style.widget.hoverBg", "style.highlightBg", "style.selectionBg",
				"style.selection.bg", "style.wLogout.bg"]
			: ["style.primaryFg", "style.accentFg", "style.secondaryFg", "style.network.uploadFg", "style.network.downloadFg",
				"style.cpu.iowaitFg", "style.selection.outline"]).filter(path => {
			const color = String(Config.get(path))
			return !seen.includes(color) && seen.push(color)
		})
	}

	implicitWidth: content.implicitWidth + 2 * theme.panel.margins
	implicitHeight: content.implicitHeight + 2 * theme.panel.margins

	onWidgetChanged: {
		_savePending()
		pickerOpen = false
		background = !(widget?.customizeText ?? false)
	}
	// The selection can change before the picker reports that an edit is done.
	onPartsChanged: _savePending()
	onBackgroundChanged: _savePending()

	function save(change: var, preview = false) {
		if ("color" in change) _pending = null
		else _savePending()
		_saver()(change, preview)
	}

	// Returns a function that saves changes to what is selected now.
	function _saver(): var {
		const target = widget
		const names = parts
		const colorKey = background ? "panelColor" : "textColor"
		return (change, preview) => {
			// The widget may have been removed since.
			if (!target?.instanceId) return
			if (names.length) {
				target.savePartStyles(names, change, preview)
				return
			}
			const settings = {}
			if ("color" in change) settings[colorKey] = change.color
			if ("size" in change) settings.textSize = change.size
			target.saveSettings(settings, preview)
		}
	}

	function _savePending() {
		const pending = _pending
		_pending = null
		pending?.save({ color: pending.color }, false)
	}

	// Takes the size as it is on screen, in points.
	function saveSize(size: real) {
		const saved = Math.max(4, Math.min(400, size / (widget?.savedScale ?? 1)))
		save({ size: Math.round(saved * 100) / 100 })
	}

	// Keeps clicks and the wheel from reaching what is below.
	MouseArea {
		anchors.fill: parent
		acceptedButtons: Qt.AllButtons
		onWheel: event => event.accepted = true
	}

	component ToolButton: UI.PanelButton {
		property bool active: false
		implicitHeight: 24
		leftPadding: theme.button.margins * 1.5
		focusPolicy: Qt.NoFocus
		background: Rectangle {
			radius: theme.button.radius
			color: parent.active || parent.hovered ? theme.button.hoverBg : theme.button.bg
			border.color: parent.active ? theme.selection.outline : "transparent"
		}
	}

	component Swatch: MouseArea {
		id: swatch
		property bool active: false
		default property alias content: face.data
		property alias face: face
		implicitWidth: 20
		implicitHeight: 20
		hoverEnabled: true
		cursorShape: Qt.PointingHandCursor

		Rectangle {
			id: face
			anchors.fill: parent
			radius: 5
			border.width: swatch.active ? 2 : 1
			border.color: swatch.active || swatch.containsMouse ? root.theme.selection.outline : root.theme.glass.borderHover
		}
	}

	ColumnLayout {
		id: content
		anchors.fill: parent
		anchors.margins: root.theme.panel.margins
		spacing: root.theme.panel.margins

		RowLayout {
			spacing: root.theme.widget.margins

			ToolButton {
				visible: !root.parts.length && !!root.widget?.customizeText && !!root.widget?.customizeAppearance
				text: qsTr("Text")
				active: !root.background
				onClicked: root.background = false
			}

			ToolButton {
				visible: !root.parts.length && !!root.widget?.customizeAppearance
				text: qsTr("Background")
				active: root.background
				onClicked: root.background = true
			}

			Repeater {
				model: root.hasColor ? root.swatches : []

				Swatch {
					required property string modelData
					face.color: Config.get(modelData)
					active: root.chosen.color === modelData
					Accessible.role: Accessible.Button
					Accessible.name: qsTr("Theme color %1").arg(modelData)
					onClicked: root.save({ color: modelData })
				}
			}

			Swatch {
				visible: root.hasColor
				active: root.pickerOpen
				Accessible.role: Accessible.Button
				Accessible.name: qsTr("Pick another color")
				face.gradient: Gradient {
					orientation: Gradient.Horizontal
					GradientStop { position: 0; color: "#ff5555" }
					GradientStop { position: 0.33; color: "#ffee55" }
					GradientStop { position: 0.66; color: "#55ddaa" }
					GradientStop { position: 1; color: "#7766ff" }
				}
				onClicked: root.pickerOpen = !root.pickerOpen
			}

			ToolButton {
				visible: root.hasSize
				text: "−"
				autoRepeat: true
				Accessible.name: qsTr("Smaller")
				onClicked: root.saveSize(root.shownSize - 1)
			}

			UI.LauncherField {
				id: sizeField
				visible: root.hasSize
				implicitWidth: 44
				implicitHeight: 24
				leftPadding: 4
				rightPadding: 4
				topPadding: 0
				bottomPadding: 0
				horizontalAlignment: TextInput.AlignHCenter
				verticalAlignment: TextInput.AlignVCenter
				Accessible.name: qsTr("Font size")
				validator: DoubleValidator { bottom: 1; top: 400; decimals: 1; notation: DoubleValidator.StandardNotation; locale: "C" }
				readonly property string shown: String(root.shownSize)
				onShownChanged: if (!activeFocus || Number(text) !== root.shownSize) text = shown
				Component.onCompleted: text = shown
				onActiveFocusChanged: {
					if (activeFocus) Qt.callLater(selectAll)
					else text = shown
				}
				onEditingFinished: if (acceptableInput && Number(text) !== root.shownSize) root.saveSize(Number(text))

				WheelHandler {
					onWheel: event => root.saveSize(root.shownSize + (event.angleDelta.y > 0 ? 1 : -1))
				}
			}

			ToolButton {
				visible: root.hasSize
				text: "+"
				autoRepeat: true
				Accessible.name: qsTr("Larger")
				onClicked: root.saveSize(root.shownSize + 1)
			}

			Repeater {
				model: root.widget?.customizeAlignment ? ["left", "center", "right"] : []

				ToolButton {
					id: alignButton
					required property string modelData
					implicitWidth: 24
					active: (root.widget?.settings.alignment ?? "center") === modelData
					Accessible.name: ({ left: qsTr("Align left"), center: qsTr("Align center"), right: qsTr("Align right") })[modelData]
					onClicked: root.widget.saveSettings({ alignment: modelData })

					contentItem: Item {
						Repeater {
							model: [12, 7, 10]

							Rectangle {
								required property int index
								required property int modelData
								width: modelData
								height: 1.5
								y: parent.height / 2 - 5 + index * 4
								x: alignButton.modelData === "left" ? 0 : alignButton.modelData === "right"
									? parent.width - width : (parent.width - width) / 2
								color: root.theme.button.fg
							}
						}
					}
				}
			}

			ToolButton {
				text: qsTr("Default")
				enabled: root.chosen.color !== undefined && root.chosen.color !== ""
					|| root.chosen.size !== undefined && root.chosen.size !== ""
				Accessible.name: qsTr("Use the theme's color and size")
				onClicked: root.save(root.settingBackground ? { color: undefined } : { color: undefined, size: undefined })
			}
		}

		ColorPicker {
			visible: root.pickerOpen && root.hasColor
			Layout.fillWidth: true
			color: root.shownColor
			onEdited: value => {
				root._pending = { color: String(value), save: root._pending?.save ?? root._saver() }
				root._pending.save({ color: root._pending.color }, true)
			}
			// Also fires without an edit, which must not replace a link to a theme color.
			onEditingFinished: root._savePending()
			// Would otherwise delete the widget.
			Keys.onDeletePressed: {}
			Keys.onPressed: event => { if (event.key === Qt.Key_Backspace) event.accepted = true }
		}
	}
}
