import QtQuick
import Quickshell
import qs.io

// Undo and redo for widgets, and for deleting notes and events. It survives a hot reload but not
// a restart.
//
// A step is a list of changes, each one of
//   { op: "set", id, path, before, after }  a value in a widget; a missing side means it was absent
//   { op: "add", id }
//   { op: "remove", id, index, instance, timers }
//   { op: "addNote" | "addEvent", id }
//   { op: "removeNote" | "removeEvent", index, item }
// Undoing a step reverses its changes and records what that changed as the step to redo. A value
// that is no longer what the step made it was edited since, such as by hand, and is left alone.
Scope {
	id: root

	// Reads and applies the widget instances.
	required property var instances
	required property var apply

	readonly property bool canUndo: saved.undoSteps !== "[]"
	readonly property bool canRedo: saved.redoSteps !== "[]"
	readonly property int _maxSteps: 200
	property var _group: null

	// Everything `change` does becomes one step. With `extendLast` it joins the previous one, for
	// a gesture that arrives in pieces, such as a held arrow key. Returns whether it did anything.
	function group(change: var, extendLast = false): bool {
		const outer = _group
		let changes
		_group = []
		try {
			change()
		} finally {
			changes = _group
			_group = outer
			if (outer) outer.push(...changes)
			else _commit(changes, extendLast)
		}
		return changes.length > 0
	}

	// For what isn't a change the user made, and so not one to undo.
	function ignore(change: var) {
		const outer = _group
		_group = []
		try {
			change()
		} finally {
			_group = outer
		}
	}

	function undo(): bool { return _replay("undoSteps", "redoSteps") }
	function redo(): bool { return _replay("redoSteps", "undoSteps") }

	function recordInstances(before: var, after: var) {
		const changes = []
		const beforeById = new Map(before.map(instance => [instance.id, instance]))
		const afterIds = new Set(after.map(instance => instance.id))
		before.forEach((instance, index) => {
			if (!afterIds.has(instance.id)) changes.push({
				op: "remove", id: instance.id, index, instance, timers: TimerStore.snapshot(instance.id),
			})
		})
		for (const instance of after) {
			const old = beforeById.get(instance.id)
			if (old) _compare(instance.id, [], old, instance, changes)
			else changes.push({ op: "add", id: instance.id })
		}
		_record(changes)
	}

	function deleteNote(id: string) {
		const removed = notes.remove(id)
		if (removed) _record([{ op: "removeNote", index: removed.index, item: removed.note }])
	}

	function deleteEvent(id: var) {
		const removed = EventStore.remove(id)
		if (removed) _record([{ op: "removeEvent", index: removed.index, item: removed.event }])
	}

	function _record(changes: var) {
		if (_group) _group.push(...changes)
		else _commit(changes, false)
	}

	function _commit(changes: var, extendLast: bool) {
		if (!changes.length) return
		const steps = JSON.parse(saved.undoSteps)
		const last = steps[steps.length - 1]
		if (extendLast && last) {
			for (const change of changes) {
				const same = change.op === "set" ? last.find(old => old.op === "set" && old.id === change.id
					&& _equal(old.path, change.path) && _equal(old.after, change.before)) : null
				if (same) same.after = change.after
				else last.push(change)
			}
		} else steps.push(changes)
		saved.undoSteps = JSON.stringify(steps.slice(-_maxSteps))
		saved.redoSteps = "[]"
	}

	function _replay(from: string, to: string): bool {
		if (_group) return false
		const steps = JSON.parse(saved[from])
		while (steps.length) {
			const step = steps.pop()
			let reversed
			_group = []
			try {
				_reverse(step)
			} finally {
				reversed = _group
				_group = null
				saved[from] = JSON.stringify(steps)
			}
			// Otherwise all of it was changed again since, and undoing it would show nothing.
			if (reversed.length) {
				saved[to] = JSON.stringify(JSON.parse(saved[to]).concat([reversed]))
				return true
			}
		}
		return false
	}

	function _reverse(step: var) {
		const before = instances()
		let next = before.slice()
		const removals = []
		for (const change of step.slice().reverse()) {
			switch (change.op) {
			case "add":
				next = next.filter(instance => instance.id !== change.id)
				break
			case "remove":
				if (!next.some(instance => instance.id === change.id)) removals.push(change)
				break
			case "set": {
				const index = next.findIndex(instance => instance.id === change.id)
				if (index >= 0) next[index] = _restored(next[index], change.path, change.after, change.before)
				break
			}
			case "addNote": deleteNote(change.id); break
			case "addEvent": deleteEvent(change.id); break
			case "removeNote":
				if (notes.insert(change.item, change.index)) _record([{ op: "addNote", id: String(change.item.id) }])
				break
			case "removeEvent":
				if (EventStore.insert(change.item, change.index)) _record([{ op: "addEvent", id: change.item.id }])
				break
			}
		}
		// Indexes are from before the step removed anything, so they are right in ascending order.
		for (const change of removals.sort((a, b) => a.index - b.index)) {
			TimerStore.restore(change.id, change.timers)
			next.splice(change.index, 0, change.instance)
		}
		if (!_equal(before, next)) apply(next)
	}

	// Lists what differs. Lists of one length are compared item by item, others as a whole.
	function _compare(id: string, path: var, before: var, after: var, changes: var) {
		if (_equal(before, after)) return
		// An added or removed object counts as its values, so that a later addition to it survives.
		if (before === undefined && _isMap(after) && Object.keys(after).length) before = {}
		if (after === undefined && _isMap(before) && Object.keys(before).length) after = {}
		const lists = Array.isArray(before) && Array.isArray(after) && before.length === after.length
		if (lists || _isMap(before) && _isMap(after)) {
			for (const key of new Set(Object.keys(before).concat(Object.keys(after))))
				_compare(id, path.concat([key]), before[key], after[key], changes)
		} else changes.push({ op: "set", id, path, before, after })
	}

	// `object` with the value at `path` replaced, if it still is `expected`. Objects this leaves
	// empty are removed.
	function _restored(object: var, path: var, expected: var, value: var): var {
		if (!path.length) return _equal(object, expected) ? value : object
		if (object === undefined && value !== undefined && expected === undefined) object = {}
		if (typeof object !== "object" || object === null) return object
		const [key, ...rest] = path
		const inner = _restored(object[key], rest, expected, value)
		if (_equal(inner, object[key])) return object
		if (Array.isArray(object)) {
			const next = object.slice()
			next[key] = inner
			return next
		}
		const next = Object.assign({}, object)
		if (inner === undefined || _isMap(inner) && !Object.keys(inner).length) delete next[key]
		else next[key] = inner
		return next
	}

	function _isMap(value: var): bool {
		return typeof value === "object" && value !== null && !Array.isArray(value)
	}

	// Ignores the order of keys, which a hand edit can change.
	function _equal(a: var, b: var): bool {
		if (a === b) return true
		if (typeof a !== "object" || typeof b !== "object" || a === null || b === null) return false
		if (Array.isArray(a) !== Array.isArray(b)) return false
		const keys = Object.keys(a).filter(key => a[key] !== undefined)
		return keys.length === Object.keys(b).filter(key => b[key] !== undefined).length
			&& keys.every(key => _equal(a[key], b[key]))
	}

	NotesFile { id: notes }

	// As text, because objects can't outlive the engine that a hot reload replaces.
	PersistentProperties {
		id: saved
		reloadableId: "widgetHistory"
		property string undoSteps: "[]"
		property string redoSteps: "[]"
	}
}
