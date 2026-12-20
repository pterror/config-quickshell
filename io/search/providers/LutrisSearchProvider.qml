import QtQuick
import QtQuick.LocalStorage as SQL
import Quickshell
import qs.io.search
import "root:/library/GameDatabase.mjs" as GameDatabase

GameLibrarySearch {
	id: root
	settingKey: "lutrisGames"
	settingsLabel: qsTr("Lutris games")
	order: 41
	store: "Lutris"
	managerPrefix: "lutris"

	library: QtObject {
		readonly property string home: Quickshell.env("HOME") || ""
		readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"

		function games(): var {
			const roots = [dataHome + "/lutris", home + "/.var/app/net.lutris.Lutris/data/lutris"];
			return Promise.all(roots.map((directory, index) => root.files.list(directory, 1, ["pga.db"]).then(entries => {
				if (!entries.length) return [];
				const rows = GameDatabase.read(SQL.LocalStorage, "launcher-lutris", entries[0].path,
					"SELECT id, name FROM library.games WHERE installed = 1");
				return rows.filter(row => /^\d+$/.test(String(row.id)) && row.name).map(row => ({
					id: String(row.id), title: row.name, source: root.store, flatpak: index === 1,
				}));
			}))).then(libraries => [].concat(...libraries));
		}
	}

	function gameResult(game: var): var {
		const url = "lutris:rungameid/" + encodeURIComponent(game.id);
		return {
			key: store + ":" + (game.flatpak ? "flatpak:" : "") + game.id,
			title: game.title,
			subtitle: game.flatpak ? qsTr("Launch in Lutris (Flatpak)") : qsTr("Launch in Lutris"),
			icon: "lutris",
			source: store,
			execute: () => {
				if (game.flatpak) Quickshell.execDetached(["flatpak", "run", "net.lutris.Lutris", url]);
				else Qt.openUrlExternally(url);
			},
		};
	}
}
