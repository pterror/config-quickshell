import QtQuick
import QtQuick.Controls as QQC
import qs

// Edits `number`, which may have decimals. The base type's `value` counts steps of the last decimal.
QQC.SpinBox {
	id: root

	property var theme: Config._.style
	property real number: 0
	property real minimum: 0
	property real maximum: 999
	property real step: 1
	property int decimals: 0
	readonly property int factor: Math.pow(10, decimals)
	signal numberModified(real number)

	implicitWidth: 92
	implicitHeight: 36
	leftPadding: theme.widget.margins
	rightPadding: up.indicator.width + theme.widget.margins
	editable: true
	hoverEnabled: true
	opacity: enabled ? 1 : 0.5
	font.family: Config._.font.family
	font.pointSize: theme.widget.fontSize

	from: Math.round(minimum * factor)
	to: Math.round(maximum * factor)
	stepSize: Math.max(1, Math.round(step * factor))
	value: Math.round(number * factor)
	textFromValue: value => String(value / factor)
	valueFromText: text => Math.round(Number(text) * factor)
	validator: RegularExpressionValidator {
		regularExpression: root.decimals ? /-?\d*\.?\d*/ : /-?\d*/
	}
	onValueModified: numberModified(value / factor)

	contentItem: TextInput {
		Accessible.name: root.Accessible.name
		text: root.displayText
		color: root.theme.widget.fg
		selectionColor: root.theme.textSelection.bg
		selectedTextColor: root.theme.widget.fg
		font: root.font
		horizontalAlignment: Qt.AlignHCenter
		verticalAlignment: Qt.AlignVCenter
		readOnly: !root.editable
		validator: root.validator
		inputMethodHints: Qt.ImhFormattedNumbersOnly
		selectByMouse: true
		clip: true
	}

	component Arrow: Item {
		id: arrow
		property bool pressed: false
		property bool hovered: false
		property alias text: label.text
		x: root.width - width
		implicitWidth: 22
		height: root.height / 2

		Rectangle {
			anchors.fill: parent
			anchors.margins: 2
			radius: root.theme.widget.radius / 2
			color: arrow.pressed || arrow.hovered ? root.theme.widget.hoverBg : "transparent"
		}

		Text {
			id: label
			anchors.centerIn: parent
			color: root.theme.widget.fg
			font.pointSize: root.theme.widget.fontSize * 0.7
		}
	}

	up.indicator: Arrow { text: "▴"; pressed: root.up.pressed; hovered: root.up.hovered }
	down.indicator: Arrow { text: "▾"; y: root.height / 2; pressed: root.down.pressed; hovered: root.down.hovered }

	background: Rectangle {
		radius: root.theme.widget.radius
		color: root.theme.primaryBg
		border.width: root.theme.widget.border
		border.color: root.activeFocus || root.hovered ? root.theme.glass.borderHover : root.theme.widget.outline
	}
}
