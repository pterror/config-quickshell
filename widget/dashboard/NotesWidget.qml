import QtQuick
import QtQuick.Layouts
import qs.component
import qs.io
import qs

// Sticky notes. Each note is free-form text, persisted as a list by NotesFile. A write changes
// only what was edited here.
DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 260
	preferredContentHeight: 260

	// Text typed here that isn't in the file yet, by note ID.
	property var unsavedText: ({})
	// The note to put the cursor in once it is shown.
	property string newNoteId: ""

	function addNote() {
		const id = Date.now()
		newNoteId = String(id)
		updateFile(notes => notes.concat([{ id, text: "" }]))
	}

	function deleteNote(noteId: string) {
		// So that undoing it brings back everything typed.
		saveEdits()
		// The note may have the keyboard, which would be lost with it, and so Ctrl+Z.
		forceActiveFocus()
		Config.widgetHistory.deleteNote(noteId)
		refresh()
	}

	function editNote(index: int, noteId: string, text: string) {
		unsavedText[noteId] = text
		noteModel.setProperty(index, "noteText", text)
		// Not restarted per edit, so continuous typing is saved too.
		saveTimer.start()
	}

	function saveEdits() {
		if (Object.keys(unsavedText).length) updateFile(notes => notes)
	}

	// The file's content with the unsaved text applied, or null if it can't be read.
	function readFile(): var {
		const data = file.read()
		if (!data) return null
		data.notes = data.notes.map(note => String(note.id) in unsavedText
			? Object.assign({}, note, { text: unsavedText[String(note.id)] }) : note)
		return data
	}

	function updateFile(change: var) {
		saveTimer.stop()
		const data = readFile()
		// Unsaved text is kept, for the next edit or the next change to the file to save.
		if (!data) return
		data.notes = change(data.notes)
		if (!file.write(data)) return
		unsavedText = ({})
		showNotes(data.notes)
	}

	function refresh() {
		const data = readFile()
		if (!data) return
		showNotes(data.notes)
		if (Object.keys(unsavedText).length) saveTimer.start()
	}

	// Changes only the rows that differ, so the other notes keep their editors.
	function showNotes(notes: var) {
		const ids = notes.map(note => String(note.id))
		for (let i = noteModel.count - 1; i >= 0; --i)
			if (!ids.includes(noteModel.get(i).noteId)) noteModel.remove(i)

		for (let i = 0; i < notes.length; ++i) {
			const noteText = String(notes[i].text ?? "")
			let row = i
			while (row < noteModel.count && noteModel.get(row).noteId !== ids[i]) ++row
			if (row >= noteModel.count) {
				noteModel.insert(i, { noteId: ids[i], noteText })
				continue
			}
			if (row !== i) noteModel.move(row, i, 1)
			noteModel.setProperty(i, "noteText", noteText)
		}
	}

	Component.onCompleted: refresh()
	Component.onDestruction: saveEdits()

	ListModel { id: noteModel }

	Timer {
		id: saveTimer
		interval: 600
		onTriggered: root.saveEdits()
	}

	NotesFile {
		id: file
		onChanged: root.refresh()
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		RowLayout {
			Layout.fillWidth: true

			Item { Layout.fillWidth: true }

			Text {
				uiText: "+ note"
				color: addArea.containsMouse ? Config._.style.panel.accent : Config._.style.panel.fg
				font.family: Config._.font.family
				font.pointSize: root.configuredTextSize()
				MouseArea {
					id: addArea
					anchors.fill: parent
					anchors.margins: -4
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: root.addNote()
				}
			}
		}

		Flickable {
			id: scroll
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			contentWidth: width
			contentHeight: noteColumn.height
			interactive: contentHeight > height

			WidgetText {
				widget: root
				parent: scroll
				anchors.centerIn: parent
				visible: noteModel.count === 0
				uiText: qsTr("No notes")
			}

			function showCursor(editor: Item) {
				const top = editor.mapToItem(noteColumn, 0, editor.cursorRectangle.y).y
				const bottom = top + editor.cursorRectangle.height
				if (top < contentY) contentY = Math.max(0, top - 6)
				else if (bottom > contentY + height) contentY = bottom + 6 - height
			}

			Column {
				id: noteColumn
				width: parent.width
				spacing: Config._.style.widget.margins

				// Not a ListView, which destroys an editor scrolled out of view.
				Repeater {
					model: noteModel
					delegate: Rectangle {
						id: card
						required property int index
						required property string noteId
						required property string noteText
						width: noteColumn.width
						height: Math.max(64, editor.contentHeight + 12)
						radius: Config._.style.widget.radius
						color: Config._.style.widget.bg

						PartOutline {
							widget: root
							part: editor.widgetPart
						}

						border.color: Config._.style.widget.outline
						border.width: Config._.style.widget.border

						Text {
							id: deleteButton
							anchors.top: parent.top
							anchors.right: parent.right
							anchors.margins: 4
							text: "×"
							color: deleteArea.containsMouse ? Config._.style.panel.accent : Config._.style.panel.fg
							font.pointSize: root.configuredTextSize() + 1
							z: 1

							MouseArea {
								id: deleteArea
								anchors.fill: parent
								anchors.margins: -4
								hoverEnabled: true
								cursorShape: Qt.PointingHandCursor
								onClicked: root.deleteNote(card.noteId)
							}
						}

						// Fills the card, so that a click anywhere on it places the cursor.
						TextEdit {
							id: editor
							anchors.fill: parent
							anchors.margins: 6
							anchors.rightMargin: 20
							readonly property string widgetPart: "text"
							readonly property real defaultSize: root.configuredTextSize()
							readonly property color defaultColor: Config._.style.widget.fg
							color: root.partColor(widgetPart, defaultColor)
							font.family: Config._.font.family
							font.pointSize: root.partSize(widgetPart, defaultSize)
							wrapMode: TextEdit.Wrap
							textFormat: TextEdit.PlainText
							selectByMouse: true
							selectionColor: Config._.style.textSelection.bg
							// Setting the text resets the cursor, selection and undo history.
							function showSavedText() {
								if (text === card.noteText) return
								showingSavedText = true
								text = card.noteText
								showingSavedText = false
							}
							function followCursor() { if (editor?.activeFocus) scroll.showCursor(editor) }
							property bool showingSavedText: false
							Component.onCompleted: {
								showSavedText()
								if (root.newNoteId !== card.noteId) return
								root.newNoteId = ""
								forceActiveFocus()
							}
							onTextChanged: {
								if (!showingSavedText && text !== card.noteText)
									root.editNote(card.index, card.noteId, text)
							}
							// Deferred until the card has its new height and place.
							onCursorRectangleChanged: Qt.callLater(followCursor)
							onActiveFocusChanged: {
								if (activeFocus) Qt.callLater(followCursor)
								else root.saveEdits()
							}
							Connections {
								target: card
								function onNoteTextChanged() { editor.showSavedText() }
							}
						}
					}
				}
			}
		}
	}
}
