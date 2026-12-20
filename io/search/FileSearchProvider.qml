import QtQuick
import Quickshell

QtObject {
	id: root

	property string query: ""
	property string folder: ""
	property int depth: 12
	property bool showHidden: false
	readonly property string term: query.trim()
	readonly property string home: Quickshell.env("HOME") || "/"
	readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"

	property int generation: 0
	property bool pending: false
	property bool failed: false
	property bool limited: false
	property var matches: []

	readonly property var results: {
		if (term.length < 3) return []
		if (depth < -1) return [status(qsTr("Use a search depth of -1 or greater"))]
		if (pending) return [status(qsTr("Searching files…"))]
		if (failed) return [status(qsTr("File search unavailable"))]
		const results = matches.map(file => ({
			title: file.name,
			subtitle: file.path,
			icon: file.directory ? "folder" : "text-x-generic",
			source: file.directory ? qsTr("Folder") : qsTr("File"),
			execute: () => Qt.openUrlExternally(files.url(file.path)),
		}))
		if (limited) results.push(status(qsTr("Search limit reached. Try a narrower folder or depth.")))
		return results
	}

	property LocalFiles files: LocalFiles {}
	property Timer debounce: Timer {
		interval: 250
		onTriggered: root.scan()
	}

	onTermChanged: reset()
	onFolderChanged: reset()
	onDepthChanged: reset()
	onShowHiddenChanged: reset()

	function reset() {
		++generation
		debounce.stop()
		matches = []
		failed = false
		limited = false
		pending = depth >= -1 && term.length >= 3
		if (pending) debounce.restart()
	}

	function roots(): var {
		const configured = folder.split(/\r?\n/).map(path => path.trim()).filter(Boolean)
		const searchDepth = depth === -1 ? Infinity : depth
		if (configured.length) {
			const paths = configured.map(path => files.path(path.replace(/^~(?=\/|$)/, home), home))
			return Promise.resolve(Array.from(new Set(paths), path => ({ path, depth: searchDepth })))
		}
		return files.read(configHome + "/user-dirs.dirs").then(text => {
			const directories = { DESKTOP: "Desktop", DOCUMENTS: "Documents", DOWNLOAD: "Downloads" }
			for (const line of text.split(/\r?\n/)) {
				const match = /^\s*XDG_(DESKTOP|DOCUMENTS|DOWNLOAD)_DIR="([^"]*)"/.exec(line)
				if (match) directories[match[1]] = match[2].replace(/^\$(?:HOME|\{HOME\})(?=\/|$)/, home)
			}
			const paths = Object.values(directories).filter(Boolean).map(path => files.path(path, home))
			return [{ path: home, depth: 0 }].concat(
				paths.filter(path => path !== home).map(path => ({ path, depth: searchDepth })))
		})
	}

	function scan() {
		const scanId = generation
		const query = term.toLowerCase()
		const terms = query.split(/\s+/)
		const found = new Map()
		const seen = new Map()
		const deadline = Date.now() + 1000
		let scanned = 0
		let next = 0

		function scanNext(queue) {
			if (scanId !== root.generation) return
			if (next >= queue.length || scanned >= 40000 || Date.now() >= deadline) {
				const ranked = Array.from(found.values()).sort((a, b) => Number(b.name.toLowerCase().startsWith(query)) - Number(a.name.toLowerCase().startsWith(query))
					|| a.name.length - b.name.length || a.name.localeCompare(b.name) || a.path.localeCompare(b.path))
				root.matches = ranked.slice(0, 30)
				root.limited = next < queue.length || scanned >= 40000
				root.pending = false
				return
			}
			const directory = queue[next++]
			if ((seen.get(directory.path) ?? -1) >= directory.depth) return scanNext(queue)
			seen.set(directory.path, directory.depth)
			return root.files.list(directory.path, 40000 - scanned, [], root.showHidden).then(entries => {
				if (scanId !== root.generation) return
				scanned += entries.length
				for (const entry of entries) {
					if (entry.directory && directory.depth > 0)
						queue.push({ path: entry.path, depth: directory.depth - 1 })
					if (terms.every(term => entry.name.toLowerCase().includes(term)))
						found.set(entry.path, entry)
				}
				return scanNext(queue)
			})
		}

		roots().then(scanNext).catch(error => {
			if (scanId !== root.generation) return
			console.warn("Launcher file search:", error)
			root.failed = true
			root.pending = false
		})
	}

	function status(title: string): var {
		return { title, icon: "folder", source: qsTr("File") }
	}
}
