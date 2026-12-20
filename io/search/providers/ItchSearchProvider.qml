import QtQuick
import qs.io.search

GameLibrarySearch {
	id: root
	settingKey: "itchGames"
	settingsLabel: qsTr("itch.io games")
	order: 40
	store: "itch.io"
	managerPrefix: "itch"
	usesLegacyCache: true
	library: ItchLibrary { files: root.files }

	function gameResult(game: var): var {
		const cover = game.coverUrl
		return {
			key: store + ":" + game.id,
			title: game.title,
			subtitle: qsTr("Launch in the itch app"),
			icon: "itch",
			iconUrl: typeof cover === "string" && /^https:\/\/img\.itch\.zone\//i.test(cover) ? cover : "",
			source: store,
			execute: () => Qt.openUrlExternally("itch://install?game_id=" + encodeURIComponent(game.id) + "&launch"),
		}
	}
}
