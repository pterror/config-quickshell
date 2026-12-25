import QtQuick
import Quickshell
import Quickshell.Io

// data/notes.json, as { notes: [{ id, text }] }. Every user reads and writes the file itself, so
// the file is how instances on other screens see an edit. Each write starts from the file's
// current content.
Scope {
	id: root

	signal changed()
	property bool _missing: false
	property bool _saveFailed: false

	// The file's content, or null if it can't be read.
	function read(): var {
		_missing = false
		file.reload()
		const content = file.text()
		if (!file.loaded && !_missing) return null
		if (!file.loaded || !content.trim()) return { notes: [] }
		let data
		try {
			data = JSON.parse(content)
		} catch (error) {
			console.warn(`Couldn't parse ${file.path}: ${error}`)
			return null
		}
		if (Array.isArray(data?.notes)) return data
		console.warn(`No list of notes in ${file.path}`)
		return null
	}

	function write(data: var): bool {
		_saveFailed = false
		file.setText(JSON.stringify(data, null, 4) + "\n")
		return !_saveFailed
	}

	// Returns { note, index }, or null if there was nothing to remove or it couldn't be saved.
	function remove(id: string): var {
		const data = read()
		const index = data ? data.notes.findIndex(note => String(note.id) === id) : -1
		if (index < 0) return null
		const [note] = data.notes.splice(index, 1)
		return write(data) ? { note, index } : null
	}

	function insert(note: var, index: int): bool {
		const data = read()
		if (!data || data.notes.some(other => String(other.id) === String(note.id))) return false
		data.notes.splice(index, 0, note)
		return write(data)
	}

	FileView {
		id: file
		path: Quickshell.env("HOME") + "/.config/quickshell/data/notes.json"
		watchChanges: true
		// Blocking, so no other instance can write between this one's read and write,
		// and the last write finishes before the widget is destroyed.
		blockAllReads: true
		blockWrites: true
		// A missing file is normal until the first note.
		printErrors: false
		onFileChanged: root.changed()
		onLoadFailed: error => {
			if (error === FileViewError.FileNotFound) root._missing = true
			else console.warn(`Couldn't read ${path}: ${FileViewError.toString(error)}`)
		}
		onSaveFailed: error => {
			root._saveFailed = true
			console.warn(`Couldn't save ${path}: ${FileViewError.toString(error)}`)
		}
	}
}
