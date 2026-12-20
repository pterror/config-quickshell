import QtQuick
import qs.io.search

GameLibrarySearch {
	id: root
	settingKey: "steamGames"
	settingsLabel: qsTr("Steam games")
	order: 30
	store: "Steam"
	managerPrefix: "steam"
	usesLegacyCache: true
	library: SteamLibrary { files: root.files }

	function gameResult(game: var): var {
		const hasIconCache = /^\d+$/.test(game.id) && Array.isArray(game.iconCaches)
			&& game.iconCaches.every(path => typeof path === "string" && path.startsWith("/"))
		return {
			key: store + ":" + game.id,
			title: game.title,
			subtitle: qsTr("Launch in Steam"),
			icon: "steam",
			iconUrl: game.iconUrl ?? "",
			loadIcon: hasIconCache ? () => library.icon(game) : null,
			source: store,
			execute: () => Qt.openUrlExternally("steam://rungameid/" + encodeURIComponent(game.id)),
		}
	}
}
