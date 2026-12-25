import QtQuick
import QtQuick.Layouts
import qs
import qs.component as UI

// Picks any color, with opacity. It draws in the window it is in, since focusing another window
// would close the widget overlay.
ColumnLayout {
	id: root

	// `done` is false while a drag or typing is still going on.
	signal picked(string color, bool done)
	property real hue: 0
	property real saturation: 0
	property real brightness: 1
	property real alpha: 1
	readonly property color color: Qt.hsva(hue, saturation, brightness, alpha)
	spacing: Config._.style.panel.margins

	// Shows a color without reporting it.
	function show(color: color) {
		// Gray has no hue and black no saturation. Keep the last ones, so the markers stay put.
		if (color.hsvHue >= 0) hue = color.hsvHue
		if (color.hsvValue > 0) saturation = color.hsvSaturation
		brightness = color.hsvValue
		alpha = color.a
		hex.text = String(color)
	}

	function pick(done: bool) {
		hex.text = String(color)
		picked(String(color), done)
	}

	component Marker: Rectangle {
		width: 12
		height: 12
		radius: 6
		color: "transparent"
		border.color: "white"
		border.width: 2

		Rectangle {
			anchors.fill: parent
			anchors.margins: -1
			radius: width / 2
			color: "transparent"
			border.color: "#80000000"
		}
	}

	// Reports positions as fractions of its size.
	component DragArea: MouseArea {
		signal dragged(real x, real y)
		anchors.fill: parent
		preventStealing: true
		cursorShape: Qt.CrossCursor

		function drag_(event) {
			dragged(Math.max(0, Math.min(1, event.x / width)), Math.max(0, Math.min(1, event.y / height)))
			root.pick(false)
		}

		onPressed: event => drag_(event)
		onPositionChanged: event => { if (pressed) drag_(event) }
		onReleased: root.pick(true)
		onCanceled: root.pick(true)
	}

	Rectangle {
		Layout.fillWidth: true
		implicitWidth: 200
		implicitHeight: 120
		color: Qt.hsva(root.hue, 1, 1, 1)

		Rectangle {
			anchors.fill: parent
			gradient: Gradient {
				orientation: Gradient.Horizontal
				GradientStop { position: 0; color: "#ffffffff" }
				GradientStop { position: 1; color: "#00ffffff" }
			}
		}

		Rectangle {
			anchors.fill: parent
			gradient: Gradient {
				GradientStop { position: 0; color: "#00000000" }
				GradientStop { position: 1; color: "#ff000000" }
			}
		}

		Marker {
			x: root.saturation * parent.width - width / 2
			y: (1 - root.brightness) * parent.height - height / 2
		}

		DragArea {
			onDragged: (x, y) => {
				root.saturation = x
				root.brightness = 1 - y
			}
		}
	}

	Rectangle {
		Layout.fillWidth: true
		implicitHeight: 14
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

		Marker {
			x: root.hue * parent.width - width / 2
			y: 1
		}

		DragArea { onDragged: x => root.hue = Math.min(x, 0.9999) }
	}

	Rectangle {
		Layout.fillWidth: true
		implicitHeight: 14
		border.color: Config._.style.panel.outline
		gradient: Gradient {
			orientation: Gradient.Horizontal
			GradientStop { position: 0; color: Qt.hsva(root.hue, root.saturation, root.brightness, 0) }
			GradientStop { position: 1; color: Qt.hsva(root.hue, root.saturation, root.brightness, 1) }
		}

		Marker {
			x: root.alpha * parent.width - width / 2
			y: 1
		}

		DragArea { onDragged: x => root.alpha = x }
	}

	UI.LauncherField {
		id: hex
		Layout.fillWidth: true
		implicitHeight: 28
		placeholderText: qsTr("#RRGGBB or #AARRGGBB")
		Accessible.name: qsTr("Color")
		validator: RegularExpressionValidator { regularExpression: /#?(?:[\da-fA-F]{6}|[\da-fA-F]{8})/ }

		function report(done) {
			const typed = text
			const value = "#" + typed.replace("#", "")
			root.show(value)
			text = typed
			root.picked(value, done)
		}

		onTextEdited: if (acceptableInput) report(false)
		onEditingFinished: if (acceptableInput) report(true)
	}
}
