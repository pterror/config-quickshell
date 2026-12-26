pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Dated events, saved to data/events.json as { id, title, when, alerted }, with `when`
// in epoch ms. `alerted` is set once DueAlerts has dealt with the event.
//
// Events used to be in ~/.config/quickshell/data wherever the checkout was. Until this checkout has
// its own file, they are read from there. That file is never written to.
Singleton {
	id: root

	readonly property list<var> events: adapter.events
	readonly property var unalertedEvents: adapter.events.filter(event => !event.alerted)

	// Epoch ms for "YYYY-MM-DD HH:MM[:SS]" in local time, or midnight without a time. NaN for
	// anything else: Date's own parser accepts more but gets some of it wrong, such as
	// reading "26 Dec 2026 14:00" as UTC and "1430" as a year.
	function parseWhen(text: string): real {
		const parts = text.trim().match(/^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T\s]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$/)
		if (!parts) return NaN
		const [year, month, day, hour, minute, second] = parts.slice(1).map(part => Number(part ?? 0))
		// Date rolls February 31 or 25:00 over into another day instead of refusing it.
		const valid = month >= 1 && month <= 12 && day >= 1 && day <= new Date(year, month, 0).getDate()
			&& hour < 24 && minute < 60 && second < 60
		return valid ? new Date(year, month - 1, day, hour, minute, second).getTime() : NaN
	}

	function add(title: string, when: real) {
		// An event entered with a past date is a record, so there is nothing to alert about.
		_save(adapter.events.concat([{ id: Date.now(), title, when, alerted: when <= Date.now() }]))
	}

	// Returns { event, index }, or null if there was nothing to remove.
	function remove(id: var): var {
		const index = adapter.events.findIndex(event => event.id === id)
		if (index < 0) return null
		// A copy, since an element of the list reads whatever is at its index later.
		const event = Object.assign({}, adapter.events[index])
		_save(adapter.events.filter(event => event.id !== id))
		return { event, index }
	}

	function insert(event: var, index: int): bool {
		if (adapter.events.some(other => other.id === event.id)) return false
		const next = Array.from(adapter.events)
		next.splice(index, 0, event)
		_save(next)
		return true
	}

	function markAlerted(id: var) {
		_save(adapter.events.map(event => event.id === id ? Object.assign({}, event, { alerted: true }) : event))
	}

	function _save(events: var) {
		adapter.events = events
		file.writeAdapter()
	}

	FileView {
		id: oldFile
		path: Quickshell.env("HOME") + "/.config/quickshell/data/events.json"
		blockLoading: true
		printErrors: false
	}

	FileView {
		id: file
		path: Quickshell.shellDir + "/data/events.json"
		// A write before the first load would replace the saved events.
		blockLoading: true
		// Keep a file-change reload from racing a subsequent edit.
		blockWrites: true
		watchChanges: true
		onFileChanged: reload()
		printErrors: false
		onLoadFailed: error => {
			if (error !== FileViewError.FileNotFound || !oldFile.text().trim()) return
			try {
				adapter.events = JSON.parse(oldFile.text()).events ?? []
			} catch (parseError) {
				console.warn(`Couldn't parse ${oldFile.path}: ${parseError}`)
			}
		}

		JsonAdapter {
			id: adapter
			property list<var> events: []
		}
	}
}
