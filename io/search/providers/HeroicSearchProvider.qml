import QtQuick
import Quickshell
import qs.io.search

GameLibrarySearch {
	id: root
	settingKey: "heroicGames"
	settingsLabel: qsTr("Heroic games")
	order: 42
	store: "Heroic"
	managerPrefix: "heroic"

	library: QtObject {
		readonly property string home: Quickshell.env("HOME") || ""
		readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"

		function readJson(path: string): var {
			return root.files.read(path).then(text => {
				try { return JSON.parse(text); }
				catch (error) { return null; }
			});
		}

		function games(): var {
			const roots = [configHome + "/heroic", home + "/.var/app/com.heroicgameslauncher.hgl/config/heroic"];
			return Promise.all(roots.map((directory, index) => readLibrary(directory, index === 1)))
				.then(libraries => [].concat(...libraries));
		}

		function readLibrary(directory: string, flatpak: bool): var {
			const epic = directory + "/legendaryConfig/legendary";
			const paths = [
				epic + "/installed.json", epic + "/manifests/installed.json",
				directory + "/gog_store/installed.json", directory + "/store_cache/gog_library.json",
				directory + "/nile_config/nile/installed.json", directory + "/nile_config/nile/library.json",
				directory + "/sideload_apps/library.json",
			];
			return Promise.all(paths.map(path => readJson(path))).then(([epicInstalled, epicManifests, gogInstalled, gogLibrary, nileInstalled, nileLibrary, sideload]) => {
				const games = new Map();
				function add(id, title, runner) {
					if ((typeof id !== "string" && typeof id !== "number") || !String(id)) return;
					games.set(runner + ":" + id, { id: String(id), title: String(title || id), runner, flatpak, source: root.store });
				}
				function folderTitle(path) {
					return typeof path === "string" ? path.split("/").filter(Boolean).pop() : "";
				}
				function entries(value) {
					return Array.isArray(value) ? value.filter(game => game && typeof game === "object") : [];
				}

				for (const [id, game] of Object.entries(epicInstalled ?? epicManifests ?? {})) {
					if (game && typeof game === "object" && !game.is_dlc)
						add(game.app_name ?? id, game.title || folderTitle(game.install_path), "legendary");
				}
				const gogTitles = new Map(entries(gogLibrary?.games).map(game => [String(game.app_name), game.title]));
				for (const game of entries(gogInstalled?.installed ?? gogInstalled)) {
					if (!game.is_dlc) add(game.appName, game.title || gogTitles.get(String(game.appName))
						|| folderTitle(game.install_path || game.instapp_path), "gog");
				}
				const nileTitles = new Map(entries(nileLibrary).map(game => [String(game.id), game.product?.title]));
				for (const game of entries(nileInstalled)) {
					add(game.id, game.title || nileTitles.get(String(game.id)) || folderTitle(game.path), "nile");
				}
				for (const game of entries(sideload?.games)) {
					if (game.is_installed) add(game.app_name, game.title, "sideload");
				}
				return Array.from(games.values());
			});
		}
	}

	function gameResult(game: var): var {
		const url = "heroic://launch/" + encodeURIComponent(game.runner) + "/" + encodeURIComponent(game.id);
		return {
			key: store + ":" + (game.flatpak ? "flatpak:" : "") + game.runner + ":" + game.id,
			title: game.title,
			subtitle: game.flatpak ? qsTr("Launch in Heroic (Flatpak)") : qsTr("Launch in Heroic"),
			icon: "com.heroicgameslauncher.hgl",
			source: store,
			execute: () => {
				if (game.flatpak) Quickshell.execDetached(["flatpak", "run", "com.heroicgameslauncher.hgl", url]);
				else Qt.openUrlExternally(url);
			},
		};
	}
}
