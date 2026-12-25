import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.component
import qs

// Sticky notes. Each note is free-form text, persisted as a list to notes.json.
// Every instance reads and writes the file itself, so the file is how instances on other
// screens see an edit. Each write starts from the file's current content and changes only
// what was edited here.
DashboardWidget {
	id: root
	customizeText: true
	implicitWidth: 260
	preferredContentHeight: 260

	// Text typed here that isn't in the file yet, by note ID.
	property var unsavedText: ({})
	property bool fileMissing: false

	function addNote() {
		updateFile(notes => notes.concat([{ id: Date.now(), text: "" }]))
	}

	function deleteNote(noteId: string) {
		updateFile(notes => notes.filter(note => String(note.id) !== noteId))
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
		fileMissing = false
		file.reload()
		const content = file.text()
		if (!file.loaded && !fileMissing) return null

		let data = { notes: [] }
		if (file.loaded && content.trim()) {
			try {
				data = JSON.parse(content)
			} catch (error) {
				console.warn(`Couldn't parse ${file.path}: ${error}`)
				return null
			}
			if (!Array.isArray(data?.notes)) {
				console.warn(`No list of notes in ${file.path}`)
				return null
			}
		}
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
		file.saveFailed = false
		file.setText(JSON.stringify(data, null, 4) + "\n")
		if (file.saveFailed) return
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

	FileView {
		id: file
		property bool saveFailed: false
		path: Quickshell.env("HOME") + "/.config/quickshell/data/notes.json"
		watchChanges: true
		// Blocking, so no other instance can write between this one's read and write,
		// and the last write finishes before the widget is destroyed.
		blockAllReads: true
		blockWrites: true
		// A missing file is normal until the first note.
		printErrors: false
		onFileChanged: root.refresh()
		onLoadFailed: error => {
			if (error === FileViewError.FileNotFound) root.fileMissing = true
			else console.warn(`Couldn't read ${path}: ${FileViewError.toString(error)}`)
		}
		onSaveFailed: error => {
			saveFailed = true
			console.warn(`Couldn't save ${path}: ${FileViewError.toString(error)}`)
		}
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: Config._.style.widget.margins

		RowLayout {
			Layout.fillWidth: true

			Item { Layout.fillWidth: true }

			Text {
				text: "+ note"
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
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true
			contentWidth: width
			contentHeight: noteColumn.height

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
						height: Math.max(64, editor.contentHeight + 28)
						radius: Config._.style.widget.radius
						color: Config._.style.widget.bg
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

						Flickable {
							anchors.fill: parent
							anchors.margins: 6
							anchors.rightMargin: 20
							contentWidth: width
							contentHeight: editor.contentHeight
							clip: true

							TextEdit {
								id: editor
								width: parent.width
								color: root.configuredColor("textColor", Config._.style.widget.fg)
								font.family: Config._.font.family
								font.pointSize: root.configuredTextSize()
								wrapMode: TextEdit.Wrap
								selectionColor: Config._.style.textSelection.bg
								// Setting the text resets the cursor, selection and undo history.
								function showSavedText() {
									if (text === card.noteText) return
									showingSavedText = true
									text = card.noteText
									showingSavedText = false
								}
								property bool showingSavedText: false
								Component.onCompleted: showSavedText()
								onTextChanged: {
									if (!showingSavedText && text !== card.noteText)
										root.editNote(card.index, card.noteId, text)
								}
								onActiveFocusChanged: if (!activeFocus) root.saveEdits()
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
}
