import QtQuick
import Quickshell
import Quickshell.Io

LauncherSearchProvider {
	id: root

	required property string store
	required property string managerPrefix
	required property var library
	property bool usesLegacyCache: false
	readonly property LocalFiles files: LocalFiles {}
	queryPrefixes: [managerPrefix]
	browsePrefixes: ["game", "games"]
	scopeLabel: qsTr("Games")
	pending: enabled && (!indexedAt || loading)

	property bool loading: false
	property real indexedAt: 0
	property var games: []
	property bool cacheRequested: false
	property bool readingLegacyCache: false
	property bool cacheReady: false

	property FileView cache: FileView {
		path: root.cacheRequested ? Quickshell.cachePath("launcher-" + root.settingKey + "-v1.json") : ""
		printErrors: false
		onLoaded: root.restoreCache(text())
		onLoadFailed: {
			if (!root.cacheRequested || root.cacheReady) return
			if (root.usesLegacyCache) root.readingLegacyCache = true
			else root.restoreCache("")
		}
		onSaveFailed: error => console.warn(root.store, "launcher cache:", error)
	}

	property FileView legacyCache: FileView {
		path: root.readingLegacyCache ? Quickshell.cachePath("launcher-games-v1.json") : ""
		printErrors: false
		onLoaded: root.restoreCache(text())
		onLoadFailed: if (root.readingLegacyCache) root.restoreCache("")
	}

	property Timer loadTimer: Timer {
		interval: 200
		onTriggered: root.refresh()
	}

	onEnabledChanged: indexedAt = 0

	function ensureLoaded() {
		if (!enabled || loading || loadTimer.running || Date.now() - indexedAt < 60000) return
		if (!cacheReady) {
			cacheRequested = true
			return
		}
		loadTimer.start()
	}

	function restoreCache(text: string) {
		if (!cacheRequested || cacheReady) return
		try {
			const saved = JSON.parse(text)
			if (Array.isArray(saved)) {
				games = saved.filter(game => game !== null && typeof game.title === "string"
					&& typeof game.id === "string" && game.id.length > 0 && game.source === store)
			}
		} catch (error) {
			// Rebuild a missing or invalid cache from the installed library.
		}
		cacheReady = true
		readingLegacyCache = false
		ensureLoaded()
	}

	function refresh() {
		if (!enabled) return
		loading = true
		failed = false
		library.games().then(installed => {
			installed.sort((a, b) => a.title.localeCompare(b.title))
			cache.setText(JSON.stringify(installed))
			games = installed
		}).catch(error => {
			failed = true
			console.warn(store, "launcher search:", error)
		}).then(() => {
			indexedAt = enabled ? Date.now() : 0
			loading = false
		})
	}

	function search(query: string): list<var> {
		Qt.callLater(ensureLoaded)
		const phrase = query.trim().toLowerCase()
		const terms = phrase.split(/\s+/)
		const matches = games.filter(game => terms.every(term => game.title.toLowerCase().includes(term)))
		matches.sort((a, b) => Number(b.title.toLowerCase().startsWith(phrase)) - Number(a.title.toLowerCase().startsWith(phrase)))
		return (phrase ? matches.slice(0, 50) : matches).map(game => root.gameResult(game))
	}
}
