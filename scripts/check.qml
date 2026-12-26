import QtQuick
import Quickshell

// Reports which parts of Quickshell and Qt load, for setup.sh. Prints a line for each part, as
// `setup-check: <part> ok` or `setup-check: <part> missing <what>`.
ShellRoot {
	id: root

	readonly property var modules: ({
		build: ["Quickshell.Bluetooth", "Quickshell.Hyprland", "Quickshell.I3", "Quickshell.Io",
			"Quickshell.Networking", "Quickshell.Services.Mpris", "Quickshell.Services.Notifications",
			"Quickshell.Services.Pam", "Quickshell.Services.Pipewire", "Quickshell.Services.SystemTray",
			"Quickshell.Wayland", "Quickshell.Widgets"],
		qml: ["Qt.labs.folderlistmodel", "QtQuick.Controls", "QtQuick.Dialogs", "QtQuick.Effects",
			"QtQuick.Layouts", "QtQuick.Shapes", "QtQuick.Templates"],
		multimedia: ["QtMultimedia"],
		quick3d: ["QtQuick3D", "QtQuick3D.Helpers"],
	})

	function loads(name: string): bool {
		try {
			Qt.createQmlObject(`import QtQuick\nimport ${name}\nQtObject {}`, root).destroy()
			return true
		} catch (error) {
			return false
		}
	}

	// The SQLite driver is a separate package from the module on some distributions.
	function opensDatabase(): bool {
		try {
			Qt.createQmlObject(`import QtQuick
				import QtQuick.LocalStorage
				QtObject {
					function open() {
						LocalStorage.openDatabaseSync("setup-check", "", "", 0).transaction(tx => tx.executeSql("SELECT 1"))
					}
				}`, root).open()
			return true
		} catch (error) {
			return false
		}
	}

	// A warning, because Fedora turns off debug messages.
	function report(part: string, missing: list<string>) {
		console.warn(`setup-check: ${part} ${missing.length ? "missing " + missing.join(", ") : "ok"}`)
	}

	// A relative URL can't leave the directory of this file.
	readonly property string directory: "file://" + Quickshell.shellDir.split("/").map(encodeURIComponent).join("/")
	Image { id: svg; source: root.directory + "/../icon/flat/add.svg" }
	Image { id: webp; source: root.directory + "/check.webp" }

	Component.onCompleted: {
		for (const part in modules) report(part, modules[part].filter(name => !loads(name)))
		report("svg", svg.status === Image.Ready ? [] : ["SVG"])
		report("imageformats", webp.status === Image.Ready ? [] : ["WebP"])
		report("sqlite", opensDatabase() ? [] : ["SQLite"])
		Qt.callLater(Qt.quit)
	}
}
