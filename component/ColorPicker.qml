import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import qs
import qs.component as UI

// Picks a color by hue, saturation, brightness, and opacity, from swatches, or as hex.
//
// Bind `color` to the value being edited and store what `edited` reports. The picker never
// assigns `color` itself.
ColumnLayout {
	id: root

	property color color: "#ffffff"
	// Offered as one-click choices. Picking one keeps the current opacity.
	property var swatches: []
	property var theme: Config._.style
	readonly property bool pressed: planeArea.pressed || hueSlider.pressed || alphaSlider.pressed
	// Fires for every change, including each step of a drag.
	signal edited(color value)
	// Fires when a drag, key press, or typed edit is done.
	signal editingFinished()

	// Grays have no hue and black has no saturation, so both are kept here while the color passes
	// through them.
	property real _hue: 0
	property real _saturation: 0
	property real _value: 1
	property real _alpha: 1
	readonly property color _current: Qt.hsva(_hue, _saturation, _value, _alpha)
	readonly property var _commonSwatches: ["#ffffff", "#9e9e9e", "#000000", "#ff5c5c", "#ffa94d",
		"#ffe066", "#69db7c", "#38d9d9", "#4dabf7", "#9775fa", "#f783ac"]
	readonly property var _allSwatches: {
		const seen = new Set()
		return Array.from(swatches).concat(_commonSwatches).map(opaque).filter(color => {
			const name = String(color)
			return !seen.has(name) && seen.add(name)
		})
	}

	spacing: theme.panel.margins

	onColorChanged: load()
	Component.onCompleted: load()

	function opaque(color: color): color { return Qt.rgba(color.r, color.g, color.b, 1) }

	function load() {
		if (String(color) === String(_current)) return
		if (color.hsvSaturation > 0 && color.hsvValue > 0) _hue = Math.max(0, color.hsvHue)
		if (color.hsvValue > 0) _saturation = color.hsvSaturation
		_value = color.hsvValue
		_alpha = color.a
	}

	function edit(changes: var) {
		const clamp = value => Math.max(0, Math.min(1, value))
		if (changes.hue !== undefined) _hue = clamp(changes.hue)
		if (changes.saturation !== undefined) _saturation = clamp(changes.saturation)
		if (changes.value !== undefined) _value = clamp(changes.value)
		if (changes.alpha !== undefined) _alpha = clamp(changes.alpha)
		edited(_current)
	}

	function pick(color: color) {
		edit({
			hue: color.hsvHue >= 0 ? color.hsvHue : _hue,
			saturation: color.hsvSaturation,
			value: color.hsvValue,
		})
		editingFinished()
	}

	Item {
		id: plane
		Layout.fillWidth: true
		implicitWidth: 240
		implicitHeight: 130
		activeFocusOnTab: true
		Accessible.role: Accessible.Slider
		Accessible.name: qsTr("Saturation and brightness")
		Accessible.focusable: true

		function move(event, saturation, value) {
			const step = event.modifiers & Qt.ShiftModifier ? 0.1 : 0.01
			root.edit({ saturation: root._saturation + saturation * step, value: root._value + value * step })
			event.accepted = true
		}

		Keys.onLeftPressed: event => move(event, -1, 0)
		Keys.onRightPressed: event => move(event, 1, 0)
		Keys.onUpPressed: event => move(event, 0, 1)
		Keys.onDownPressed: event => move(event, 0, -1)
		Keys.onReleased: event => {
			if (!event.isAutoRepeat && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key))
				root.editingFinished()
		}

		Rectangle {
			anchors.fill: parent
			radius: 6
			gradient: Gradient {
				orientation: Gradient.Horizontal
				GradientStop { position: 0; color: "#ffffff" }
				GradientStop { position: 1; color: Qt.hsva(root._hue, 1, 1, 1) }
			}
		}

		Rectangle {
			anchors.fill: parent
			radius: 6
			border.width: plane.activeFocus ? 2 : 1
			border.color: plane.activeFocus ? root.theme.glass.borderHover : root.theme.widget.outline
			gradient: Gradient {
				GradientStop { position: 0; color: "#00000000" }
				GradientStop { position: 1; color: "#000000" }
			}
		}

		Rectangle {
			x: root._saturation * plane.width - width / 2
			y: (1 - root._value) * plane.height - height / 2
			width: 16
			height: 16
			radius: 8
			color: root.opaque(root._current)
			border.width: 2
			border.color: "#ffffff"

			Rectangle {
				anchors.fill: parent
				anchors.margins: -1
				radius: width / 2
				color: "transparent"
				border.color: "#000000"
			}
		}

		MouseArea {
			id: planeArea
			anchors.fill: parent
			preventStealing: true
			cursorShape: Qt.CrossCursor

			function apply(event) {
				root.edit({ saturation: event.x / width, value: 1 - event.y / height })
			}

			onPressed: event => {
				plane.forceActiveFocus(Qt.MouseFocusReason)
				apply(event)
			}
			onPositionChanged: event => apply(event)
			onReleased: root.editingFinished()
			onCanceled: root.editingFinished()
		}
	}

	component ChannelSlider: T.Slider {
		id: slider
		property alias track: trackSlot.data
		Layout.fillWidth: true
		implicitWidth: 240
		implicitHeight: 20
		stepSize: 0.01
		wheelEnabled: false
		onPressedChanged: if (!pressed) root.editingFinished()

		background: Item {
			id: trackSlot
		}

		handle: Rectangle {
			x: slider.visualPosition * (slider.width - width)
			width: 10
			height: slider.height
			radius: 4
			color: "#ffffff"
			border.width: slider.activeFocus ? 3 : 1
			border.color: slider.activeFocus ? "#1a73e8" : "#000000"
		}
	}

	ChannelSlider {
		id: hueSlider
		Accessible.name: qsTr("Hue")
		value: root._hue
		onMoved: root.edit({ hue: value })
		track: Rectangle {
			anchors.fill: parent
			anchors.margins: 3
			radius: 6
			gradient: Gradient {
				orientation: Gradient.Horizontal
				GradientStop { position: 0; color: "#ff0000" }
				GradientStop { position: 1 / 6; color: "#ffff00" }
				GradientStop { position: 2 / 6; color: "#00ff00" }
				GradientStop { position: 3 / 6; color: "#00ffff" }
				GradientStop { position: 4 / 6; color: "#0000ff" }
				GradientStop { position: 5 / 6; color: "#ff00ff" }
				GradientStop { position: 1; color: "#ff0000" }
			}
		}
	}

	ChannelSlider {
		id: alphaSlider
		Accessible.name: qsTr("Opacity")
		value: root._alpha
		onMoved: root.edit({ alpha: value })
		track: Item {
			anchors.fill: parent
			anchors.margins: 3

			Row {
				anchors.fill: parent
				clip: true
				Repeater {
					model: Math.ceil(parent.width / 7)
					Rectangle {
						required property int index
						width: 7
						height: 14
						color: index % 2 ? "#ffffff" : "#8a8a8a"
					}
				}
			}

			Rectangle {
				anchors.fill: parent
				gradient: Gradient {
					orientation: Gradient.Horizontal
					GradientStop { position: 0; color: "transparent" }
					GradientStop { position: 1; color: root.opaque(root._current) }
				}
			}
		}
	}

	RowLayout {
		Layout.fillWidth: true
		spacing: root.theme.panel.margins

		ColorSwatch {
			swatchColor: root._current
			outline: root.theme.widget.outline
			implicitWidth: 36
			implicitHeight: 36
		}

		LauncherField {
			id: hex
			readonly property string shown: String(root._current)
			theme: root.theme
			Layout.fillWidth: true
			Layout.minimumWidth: 80
			Layout.maximumWidth: 140
			Accessible.name: qsTr("Hex color")
			Accessible.description: qsTr("#RRGGBB, or #AARRGGBB with opacity first")
			validator: RegularExpressionValidator { regularExpression: /#(?:[\da-fA-F]{6}|[\da-fA-F]{8})/ }
			onShownChanged: if (!activeFocus) text = shown
			Component.onCompleted: text = shown
			onActiveFocusChanged: if (!activeFocus) text = shown
			onTextEdited: if (acceptableInput) {
				const typed = Qt.color(text)
				root.edit({
					hue: typed.hsvHue >= 0 ? typed.hsvHue : root._hue,
					saturation: typed.hsvSaturation,
					value: typed.hsvValue,
					alpha: typed.a,
				})
			}
			onEditingFinished: if (acceptableInput) root.editingFinished()
		}

		UI.Text {
			Layout.fillWidth: true
			horizontalAlignment: Text.AlignLeft
			text: qsTr("%1% opaque").arg(Math.round(root._alpha * 100))
			elide: Text.ElideRight
			theme: root.theme
		}
	}

	Flow {
		Layout.fillWidth: true
		spacing: root.theme.widget.margins

		Repeater {
			model: root._allSwatches

			T.AbstractButton {
				id: swatch
				required property color modelData
				implicitWidth: 26
				implicitHeight: 26
				Accessible.name: qsTr("Use %1").arg(String(modelData))
				onClicked: root.pick(modelData)
				Keys.onReturnPressed: click()

				background: Rectangle {
					radius: 6
					color: swatch.modelData
					border.width: swatch.visualFocus || swatch.hovered ? 3 : 1
					border.color: swatch.visualFocus || swatch.hovered ? root.theme.glass.borderHover : root.theme.widget.outline
				}
			}
		}
	}
}
