import QtQuick
import Quickshell

QtObject {
	required property LocalFiles files
	readonly property string home: Quickshell.env("HOME") || ""
	readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"

	function fields(text: string, name: string): var {
		const pattern = new RegExp('"' + name + '"\\s*"((?:\\\\.|[^"\\\\])*)"', "gi")
		const values = []
		for (let match = pattern.exec(text); match; match = pattern.exec(text))
			values.push(match[1].replace(/\\(["\\])/g, "$1"))
		return values
	}

	function games(): var {
		const clients = [
			dataHome + "/Steam",
			home + "/.steam/steam",
			home + "/.steam/root",
			home + "/.var/app/com.valvesoftware.Steam/data/Steam",
		]
		const roots = clients.map(client => client + "/steamapps")
		return Promise.all(roots.map(path => files.read(path + "/libraryfolders.vdf"))).then(configs => {
			const libraries = new Set()
			const cacheRoots = []
			const seen = new Set()
			for (let i = 0; i < configs.length; ++i) {
				const config = configs[i]
				// Steam commonly exposes the same installation through several symlinks.
				if (config && seen.has(config)) continue
				if (config) seen.add(config)
				libraries.add(roots[i])
				cacheRoots.push(clients[i] + "/appcache/librarycache")
				for (const library of fields(config, "path")) {
					if (library.startsWith("/")) libraries.add(files.path(library + "/steamapps", "/"))
				}
			}

			const installed = new Map()
			return files.inBatches(Array.from(libraries), library => readLibrary(library, installed))
				.then(() => Array.from(installed.values(), game => {
					game.iconCaches = cacheRoots
					return game
				}))
		})
	}

	function icon(game: var): var {
		if (game.iconRequest) return game.iconRequest

		const themed = Quickshell.iconPath("steam_icon_" + game.id, true)
		if (themed) {
			game.iconUrl = themed
			return Promise.resolve(themed)
		}

		function fromCache(index) {
			if (index >= game.iconCaches.length) return ""
			const cache = game.iconCaches[index]
			return files.list(cache + "/" + game.id).then(images => {
				// The hash-named image is Steam's small app icon.
				const cached = images.find(image => !image.directory && /^[a-f0-9]{40}\.(?:jpg|png)$/i.test(image.name))
				if (cached) return files.url(cached.path)
				return files.list(cache, 1, [game.id + "_icon.jpg", game.id + "_icon.png"]).then(legacy =>
					legacy.length ? files.url(legacy[0].path) : fromCache(index + 1))
			})
		}

		game.iconRequest = fromCache(0).then(url => {
			game.iconUrl = url
			return url
		})
		return game.iconRequest
	}

	function readLibrary(library: string, installed: var): var {
		return files.list(library + "/common").then(common => {
			const folders = new Set(common.filter(file => file.directory).map(file => file.name))
			if (!folders.size) return

			return files.list(library).then(entries => {
				const manifests = entries.filter(file => /^appmanifest_\d+\.acf$/.test(file.name))
				return files.inBatches(manifests, file => files.read(file.path)).then(contents => {
					for (const text of contents) {
						const appId = fields(text, "appid")[0]
						const title = fields(text, "name")[0]
						const folder = fields(text, "installdir")[0]
						if (/^\d+$/.test(appId ?? "") && title && folders.has(folder))
							installed.set(appId, { id: appId, title, source: "Steam" })
					}
				})
			})
		})
	}
}
