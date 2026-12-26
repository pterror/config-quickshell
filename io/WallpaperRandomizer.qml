import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import qs
import "root:/library/Arrays.mjs" as Arrays
import "root:/library/Random.mjs" as Random

QtObject {
	property real seed: Config._.wallpapers.seed
	property var wallpapers: getWallpapers()
	readonly property var random: new Random.Random()
	readonly property url _wantedFolder: "file://" + Config._.wallpapers.folder
	readonly property FolderListModel folder: FolderListModel {
		showDirs: false; showOnlyReadable: true
		folder: _wantedFolder
		nameFilters: Config._.wallpapers.formats
		onStatusChanged: if (status == FolderListModel.Ready) wallpapers = getWallpapers()
	}

	function getWallpapers() {
		random.seed(seed)
		const unshuffled = []
		// FolderListModel lists the working directory instead of a folder that doesn't exist.
		const count = folder.folder.toString() === _wantedFolder.toString() ? folder.count : 0
		for (let i = 0; i < count; i += 1) {
			unshuffled.push(folder.get(i, "filePath"))
		}
		let shuffled = Arrays.shuffle(unshuffled, () => random.random())
		const newWallpapers = {}
		for (const screen of Quickshell.screens) {
			if (shuffled.length === 0) {
				shuffled = Arrays.shuffle(unshuffled, () => random.random());
			}
			const path = shuffled.pop();
			newWallpapers[screen.name] = path ? "file://" + path : undefined;
		}
		if (Config._.debug) {
			console.log("New wallpapers:", JSON.stringify(newWallpapers))
		}
		return newWallpapers
	}
	
	onSeedChanged: wallpapers = getWallpapers()
}
