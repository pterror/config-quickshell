import QtQuick
import qs

// Two-digit number input. Reports each edit as it is typed, so that a button press right
// after typing sees the new value.
Rectangle {
	id: root

	property int value: 0
	property int max: 99
	signal valueEdited(int v)
	property var widget: null
	property string widgetPart: ""
	property real defaultSize: Config._.style.widget.fontSize
	property color defaultColor: Config._.style.widget.fg

	implicitWidth: Math.max(28, Math.ceil(metrics.advanceWidth) + 10)
	implicitHeight: Math.max(20, Math.ceil(metrics.height))
	radius: Config._.style.widget.radius
	color: Config._.style.widget.bg
	border.color: input.activeFocus ? Config._.style.widget.accent : Config._.style.widget.outline
	border.width: Config._.style.widget.border

	function showValue() { input.text = String(value).padStart(2, "0") }

	// Leaves text that already means this value alone, so typing isn't reformatted.
	onValueChanged: if (Number(input.text) !== value) showValue()
	Component.onCompleted: showValue()

	TextMetrics {
		id: metrics
		font: input.font
		text: "00"
	}

	PartOutline {
		widget: root.widget
		part: root.widgetPart
	}

	TextInput {
		id: input
		anchors.fill: parent
		horizontalAlignment: Text.AlignHCenter
		verticalAlignment: Text.AlignVCenter
		color: root.widget?.partColor(root.widgetPart, root.defaultColor) ?? root.defaultColor
		font.family: Config._.font.family
		font.pointSize: root.widget?.partSize(root.widgetPart, root.defaultSize) ?? root.defaultSize
		validator: IntValidator { bottom: 0; top: root.max }
		selectByMouse: true
		selectionColor: Config._.style.textSelection.bg
		activeFocusOnTab: true
		onTextEdited: root.valueEdited(Number(text))
		onActiveFocusChanged: {
			// Deferred past the mouse press that gives focus, which places the cursor.
			if (activeFocus) Qt.callLater(selectAll)
			else root.showValue()
		}
	}
}
