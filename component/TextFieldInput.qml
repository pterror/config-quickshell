import QtQuick

// A text field whose control can be chosen, such as a morse key. Use it like a Qt Quick TextField,
// and bind `control` to a setting.
ControlLoader {
	id: root

	property string text: ""
	property string placeholderText: ""
	// As in TextInput, for passwords.
	property int echoMode: TextInput.Normal
	// Fires when the user changes the text.
	signal textEdited()
	signal accepted()

	kind: "text"
	members: ["text", "textEdited", "accepted"]
	plain: LauncherField {}

	function _take() {
		if (item.text === text) return
		write.value = item.text
		write.start()
	}

	function clear() { if (item) item.text = "" }

	onAttached: {
		const current = item
		item.text = text
		if (item.placeholderText !== undefined) item.placeholderText = Qt.binding(() => root.placeholderText)
		if (item.echoMode !== undefined) item.echoMode = Qt.binding(() => root.echoMode)
		item.textChanged.connect(() => { if (item === current) _take() })
		item.textEdited.connect(() => {
			if (item !== current) return
			// A field reports the edit before the change.
			_take()
			textEdited()
		})
		item.accepted.connect(() => { if (item === current) accepted() })
	}
	onTextChanged: if (item && item.text !== text) item.text = text

	// Animations write a property without removing its binding.
	PropertyAction {
		id: write
		target: root
		property: "text"
	}
}
