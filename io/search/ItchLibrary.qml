import QtQuick
import QtQuick.LocalStorage as SQL
import Quickshell
import "root:/library/GameDatabase.mjs" as GameDatabase

QtObject {

	required property LocalFiles files
	readonly property string home: Quickshell.env("HOME") || ""
	readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"

	function installs(path: string): var {
		return GameDatabase.read(SQL.LocalStorage, "launcher-itch", path, `
			SELECT games.id, games.title, games.cover_url, caves.custom_install_folder,
			       install_locations.path, caves.install_folder_name
			FROM library.caves
			JOIN library.games ON games.id = caves.game_id
			LEFT JOIN library.install_locations ON install_locations.id = caves.install_location_id
			WHERE caves.installed_at IS NOT NULL
			  AND COALESCE(caves.morphing, 0) = 0
		`)
	}

	function games(): var {
		const roots = [configHome + "/itch", home + "/.var/app/io.itch.itch/config/itch"]
		return Promise.all(roots.map(config => files.list(config + "/db"))).then(listings => {
			const directories = new Map()
			const candidates = []
			for (const entries of listings) {
				const db = entries.find(entry => entry.name === "butler.db" && !entry.directory)
				if (!db) continue
				for (const game of installs(db.path)) {
					const location = game.custom_install_folder || (game.path && game.install_folder_name
						? game.path + "/" + game.install_folder_name : "")
					if (!location.startsWith("/") || !game.title || !/^\d+$/.test(String(game.id))) continue
					const target = files.path(location, "/")
					const parent = target.slice(0, target.lastIndexOf("/")) || "/"
					directories.set(parent, null)
					candidates.push({ game, target, parent })
				}
			}

			return files.inBatches(Array.from(directories.keys()), parent =>
				files.list(parent).then(entries => {
					directories.set(parent, new Set(entries.filter(entry => entry.directory).map(entry => entry.path)))
				})).then(() => {
				const installed = new Map()
				for (const { game, target, parent } of candidates) {
					if (directories.get(parent).has(target))
						installed.set(game.id, {
							id: String(game.id), title: game.title, source: "itch.io", coverUrl: game.cover_url || "",
						})
				}
				return Array.from(installed.values())
			})
		})
	}
}
