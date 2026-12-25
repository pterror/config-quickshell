import QtQuick
import qs

// Two-digit number input. Reports each edit as it is typed, so that a button press right
// after typing sees the new value.
Rectangle {
	id: root

	property int value: 0
	property int max: 99
	signal valueEdited(int v)

	implicitWidth: 32
	implicitHeight: 24
	radius: Config._.style.widget.radius
	color: Config._.style.widget.bg
	border.color: input.activeFocus ? Config._.style.widget.accent : Config._.style.widget.outline
	border.width: Config._.style.widget.border

	function showValue() { input.text = String(value).padStart(2, "0") }

	// Leaves text that already means this value alone, so typing isn't reformatted.
	onValueChanged: if (Number(input.text) !== value) showValue()
	Component.onCompleted: showValue()

	TextInput {
		id: input
		anchors.fill: parent
		horizontalAlignment: Text.AlignHCenter
		verticalAlignment: Text.AlignVCenter
		color: Config._.style.widget.fg
		font.family: Config._.font.family
		font.pointSize: Config._.style.widget.fontSize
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
