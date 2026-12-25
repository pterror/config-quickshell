import QtQuick
import Quickshell
import Quickshell.Io

// Keeps the settings the user chose in a JSON file and applies them over their defaults.
//
// `settings` is a tree of QtObjects whose properties hold the defaults, which may be bound to
// other settings. A chosen value overrides its property through a Binding, so resetting it brings
// back the default or its binding. Assigning to a setting directly neither saves it nor marks it
// as chosen.
//
// A path joins the property names with dots, as in "style.glass.radius". It can also name a key
// inside a setting that holds an object, as in "launcher.weather". Such an object is merged over
// its default, so only the chosen keys are saved.
Scope {
	id: store

	required property QtObject settings
	required property string path
	// Paths in `settings` that hold state or runtime values. They are neither read nor saved.
	property list<string> excluded: []
	// Why the file can't be used, or "". Nothing is saved while this is set.
	property string fileError: ""

	// The file's content, including keys that aren't settings. Replace it instead of changing it.
	property var _chosen: ({})
	// path -> { target, name, kind, defaults, override, json }
	property var _entries: ({})
	property bool _saveFailed: false
	// Values shown by preview() and not saved yet, by path.
	property var _previewed: ({})

	function get(path: string): var {
		return path.split(".").reduce((value, key) => value?.[key], settings)
	}

	// Picks up a hand edit whose change notification hasn't arrived yet.
	function refresh() { _load(false) }

	// Whether the file holds this setting or, for a group, any setting in it.
	function isChosen(path: string): bool {
		const chosen = _chosen
		return _pathsAt(path).some(path => _lookup(chosen, path) !== undefined)
	}

	// Takes { path: value }. Returns whether the values were applied and saved.
	function set(values: var): bool {
		const next = _checked(values)
		if (!next) return false
		const paths = Object.keys(next)
		_endPreview(paths)
		return _change(chosen => {
			for (const path of paths) _assign(chosen, path, next[path])
		})
	}

	// Applies { path: value } without saving, for a value that is still changing, as while a slider
	// is dragged. End it with set() or reset(). Returns whether the values are valid.
	function preview(values: var): bool {
		const next = _checked(values)
		if (!next) return false
		_previewed = Object.assign({}, _previewed, next)
		_apply(_withPreview(_chosen))
		return true
	}

	// Resets settings, or every setting in a group. Returns whether the change was applied and saved.
	function reset(paths: var): bool {
		const found = []
		for (const path of paths) {
			const matches = _pathsAt(path)
			if (!matches.length) {
				console.warn(`${path} isn't a setting`)
				return false
			}
			found.push(...matches)
		}
		_endPreview(found)
		return _change(chosen => {
			for (const path of found) _remove(chosen, path)
		})
	}

	// Adds keys to the default of a setting that holds an object, for defaults that belong to
	// parts of the shell loaded later.
	function addDefaults(path: string, values: var) {
		const entry = _entries[path]
		entry.defaults = Object.assign({}, entry.defaults, values)
		if (entry.override) entry.override.value = Object.assign({}, entry.defaults, _lookup(_chosen, path))
		else entry.target[entry.name] = entry.defaults
	}

	// Returns the values as they are stored, or null if one of them isn't valid.
	function _checked(values: var): var {
		const next = {}
		for (const path of Object.keys(values)) {
			const kind = _kindAt(path)
			const value = _plain(values[path])
			if (!kind || !_accepts(kind, value)) {
				console.warn(kind ? `${path} needs a ${kind}` : `${path} isn't a setting`)
				return null
			}
			next[path] = value
		}
		return next
	}

	function _withPreview(values: var): var {
		const paths = Object.keys(_previewed)
		if (!paths.length) return values
		const next = JSON.parse(JSON.stringify(values))
		for (const path of paths) _assign(next, path, _previewed[path])
		return next
	}

	function _endPreview(paths: var) {
		const next = Object.assign({}, _previewed)
		for (const path of paths) delete next[path]
		_previewed = next
	}

	function _change(edit: var): bool {
		refresh()
		const next = JSON.parse(JSON.stringify(_chosen))
		edit(next)
		for (const path of excluded) _remove(next, path)
		_apply(next)
		if (fileError) {
			console.warn(`Not saving over ${path}: ${fileError}`)
			return false
		}
		_saveFailed = false
		file.setText(JSON.stringify(next, null, 4) + "\n")
		return !_saveFailed
	}

	// An editor can leave the file missing or incomplete for a moment. Unless `settled`, such a
	// file is checked again before the settings follow it.
	function _load(settled: bool) {
		const { values, error } = _read()
		fileError = error
		if (values) {
			settle.stop()
			_apply(_withPreview(values))
		} else if (!settled) {
			settle.restart()
		} else if (error) {
			console.warn(`Keeping the current settings, can't read ${path}: ${error}`)
		} else {
			_apply(_withPreview({}))
		}
	}

	// Returns neither values nor an error if the file doesn't exist.
	function _read(): var {
		const file = reader.createObject(store, { path })
		const text = file.text()
		const error = file.error
		file.destroy()
		if (error === FileViewError.FileNotFound) return { values: null, error: "" }
		if (error !== FileViewError.Success) return { values: null, error: FileViewError.toString(error) }
		try {
			const values = JSON.parse(text)
			return _isMap(values) ? { values, error: "" } : { values: null, error: "it doesn't hold a JSON object" }
		} catch (error) {
			return { values: null, error: error.message }
		}
	}

	function _apply(next: var) {
		if (JSON.stringify(next) === JSON.stringify(_chosen)) return
		_chosen = next
		for (const path of Object.keys(_entries)) {
			const entry = _entries[path]
			let value = _lookup(next, path)
			const json = JSON.stringify(value)
			if (json === entry.json) continue
			entry.json = json
			if (value !== undefined && !_accepts(entry.kind, value)) {
				console.warn(`Ignoring ${path} in ${store.path}: it needs a ${entry.kind}`)
				value = undefined
			}
			if (value === undefined) {
				if (!entry.override) continue
				entry.override.when = false
				entry.override.destroy()
				entry.override = null
				// The Binding brings back the default it replaced, which addDefaults() may have extended.
				if (entry.kind === "object") entry.target[entry.name] = entry.defaults
				continue
			}
			if (entry.kind === "object") value = Object.assign({}, entry.defaults, value)
			if (entry.override) entry.override.value = value
			else entry.override = override.createObject(store, { target: entry.target, property: entry.name, value })
		}
	}

	function _collect(object: QtObject, prefix: string) {
		for (const name of Object.keys(object)) {
			const value = object[name]
			const path = prefix + name
			if (name === "objectName" || typeof value === "function" || excluded.includes(path)) continue
			if (value instanceof QtObject) {
				_collect(value, path + ".")
				continue
			}
			const kind = _kindOf(value)
			_entries[path] = { target: object, name, kind, defaults: kind === "object" ? value : null, override: null }
		}
	}

	function _pathsAt(path: string): var {
		return _kindAt(path) ? [path] : Object.keys(_entries).filter(candidate => candidate.startsWith(path + "."))
	}

	// The kind of value a setting takes, or "" if the path isn't a setting.
	function _kindAt(path: string): string {
		if (_entries[path]) return _entries[path].kind
		const parent = Object.keys(_entries).find(parent => path.startsWith(parent + ".") && _entries[parent].kind === "object")
		return parent ? _kindOf(_lookup(_entries[parent].defaults, path.slice(parent.length + 1))) : ""
	}

	function _kindOf(value: var): string {
		if (value === undefined || value === null) return "value"
		if (typeof value !== "object") return typeof value
		if (value.length !== undefined) return "list"
		if (value.hslHue !== undefined) return "color"
		return "object"
	}

	function _accepts(kind: string, value: var): bool {
		switch (kind) {
		case "value": return value !== undefined
		case "list": return Array.isArray(value)
		case "object": return _isMap(value)
		case "color": return typeof value === "string" && _isColor(value)
		default: return typeof value === kind
		}
	}

	function _isColor(text: string): bool {
		try { return !!Qt.color(text) } catch (error) { return false }
	}

	function _isMap(value: var): bool {
		return typeof value === "object" && value !== null && !Array.isArray(value)
	}

	// Converts to what JSON holds. Colors and URLs become strings.
	function _plain(value: var): var {
		if (_kindOf(value) === "color" || value instanceof URL) return String(value)
		const json = JSON.stringify(value)
		return json === undefined ? undefined : JSON.parse(json)
	}

	function _lookup(object: var, path: string): var {
		for (const key of path.split(".")) {
			if (!_isMap(object) || !Object.prototype.hasOwnProperty.call(object, key)) return undefined
			object = object[key]
		}
		return object
	}

	function _assign(object: var, path: string, value: var) {
		const keys = path.split(".")
		const last = keys.pop()
		for (const key of keys) {
			if (!_isMap(object[key])) object[key] = {}
			object = object[key]
		}
		object[last] = value
	}

	// Also removes the objects this leaves empty.
	function _remove(object: var, path: string) {
		if (_lookup(object, path) === undefined) return
		const split = path.lastIndexOf(".")
		const parentPath = path.slice(0, Math.max(0, split))
		const parent = parentPath ? _lookup(object, parentPath) : object
		delete parent[path.slice(split + 1)]
		if (parentPath && !Object.keys(parent).length) _remove(object, parentPath)
	}

	Component {
		id: override
		Binding {}
	}

	Timer {
		id: settle
		interval: 500
		onTriggered: store._load(true)
	}

	FileView {
		id: file
		path: store.path
		preload: false
		blockWrites: true
		printErrors: false
		watchChanges: true
		onFileChanged: store._load(false)
		onSaveFailed: error => {
			store._saveFailed = true
			console.warn(`Couldn't save ${store.path}: ${FileViewError.toString(error)}`)
		}
	}

	// FileView.reload() can only finish later, so each read uses a new FileView.
	Component {
		id: reader
		FileView {
			property int error: FileViewError.Success
			preload: false
			blockLoading: true
			printErrors: false
			onLoadFailed: error => this.error = error
		}
	}

	// Quickshell 0.3.2 can crash if hot reload moves a reused Wayland panel
	// to the fallback monitor. Load config.json before windows are reused.
	Component.onCompleted: {
		_collect(settings, "")
		_load(true)
	}
}
