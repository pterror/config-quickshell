import QtQuick
import Quickshell
import Quickshell.Io

// data/notes.json, as { notes: [{ id, text }] }. Every user reads and writes the file itself, so
// the file is how instances on other screens see an edit. Each write starts from the file's
// current content.
//
// Notes used to be in ~/.config/quickshell/data wherever the checkout was. Until this checkout has
// its own file, they are read from there. That file is never written to.
Scope {
	id: root

	signal changed()
	property bool _saveFailed: false

	// The file's content, or null if it can't be read.
	function read(): var {
		file.missing = false
		file.reload()
		file.text()
		return file.missing ? _parse(oldFile) : _parse(file)
	}

	function _parse(file: var): var {
		file.missing = false
		const content = file.text()
		if (!file.loaded && !file.missing) return null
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

	component NotesView: FileView {
		property bool missing: false
		// A missing file is normal until the first note.
		printErrors: false
		onLoadFailed: error => {
			if (error === FileViewError.FileNotFound) missing = true
			else console.warn(`Couldn't read ${path}: ${FileViewError.toString(error)}`)
		}
	}

	NotesView {
		id: oldFile
		path: Quickshell.env("HOME") + "/.config/quickshell/data/notes.json"
		blockAllReads: true
	}

	NotesView {
		id: file
		path: Quickshell.shellDir + "/data/notes.json"
		watchChanges: true
		// Blocking, so no other instance can write between this one's read and write,
		// and the last write finishes before the widget is destroyed.
		blockAllReads: true
		blockWrites: true
		onFileChanged: root.changed()
		onSaveFailed: error => {
			root._saveFailed = true
			console.warn(`Couldn't save ${path}: ${FileViewError.toString(error)}`)
		}
	}
}
