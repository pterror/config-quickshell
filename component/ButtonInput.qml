import QtQuick

// A button whose control can be chosen, such as a game that has to be won. Use it like a Qt Quick
// Button, and bind `control` to a setting. canceled() fires when the game is lost.
ControlLoader {
	id: root

	property string text: ""
	readonly property bool pressed: item?.pressed ?? false
	signal clicked()
	signal canceled()

	kind: "button"
	members: ["text", "clicked", "canceled"]
	plain: PanelButton {}

	onAttached: {
		const current = item
		item.text = Qt.binding(() => root.text)
		item.clicked.connect(() => { if (item === current) clicked() })
		item.canceled.connect(() => { if (item === current) canceled() })
	}
}
