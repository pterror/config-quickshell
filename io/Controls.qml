pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs
// Quickshell only knows the folders that something it has read imports, and reloads when a file
// in one of them changes.
import qs.target
import qs.control.value as ValueControls
import qs.control.button as ButtonControls
import qs.control.text as TextControls
import qs.target.value as ValueTargets
import qs.target.button as ButtonTargets
import qs.target.text as TextTargets

// Finds the controls that can be chosen in the configuration and the things they can drive. Each is
// a file, and its name without `.qml` is what the configuration calls it:
//   control/<kind>/   the controls
//   target/<kind>/    what they drive
// The kinds are "value", "button", and "text". README.md in control/ describes them.
Singleton {
	id: root

	readonly property var kinds: ["value", "button", "text"]
	// The names in each folder, by kind. They arrive shortly after startup, and choosing one by its
	// name doesn't need them.
	readonly property var controls: _names("control")
	readonly property var targets: _names("target")

	// Whether the page for trying controls is open, and a request to bring it to the front.
	property bool pageOpen: false
	signal pageRequested()

	function showPage() {
		pageRequested()
		pageOpen = true
	}

	// Lists the controls of a kind as choices for a setting.
	function choices(kind: string, plainLabel: string): var {
		return [{ label: plainLabel, value: "" }].concat(controls[kind].map(name => ({ label: label(name), value: name })))
	}

	// "HandCrank" -> "Hand crank"
	function label(name: string): string {
		const words = name.replace(/([a-z\d])([A-Z])/g, (_, end, start) => end + " " + start.toLowerCase())
		return words.charAt(0).toUpperCase() + words.slice(1)
	}

	function controlUrl(kind: string, name: string): url {
		return kinds.includes(kind) && /^\w+$/.test(name) ? Qt.resolvedUrl(`../control/${kind}/${name}.qml`) : ""
	}

	// Creates what a name in target/ stands for, or returns null. Its `kind` says which controls fit.
	function createTarget(name: string, parent: QtObject, properties: var): QtObject {
		if (!/^\w+$/.test(name)) return null
		const errors = []
		for (const kind of kinds) {
			const component = Qt.createComponent(Qt.resolvedUrl(`../target/${kind}/${name}.qml`), Component.PreferSynchronous)
			const target = component.status === Component.Ready ? component.createObject(parent, properties) : null
			if (!target && !component.errorString().includes("File not found")) errors.push(component.errorString())
			component.destroy()
			if (target) return target
		}
		console.warn(`Could not load ${name} from target/:`, errors.join("\n") || "there is no such file")
		return null
	}

	function _names(folder: string): var {
		const names = {}
		for (const kind of kinds) names[kind] = []
		for (let i = 0; i < folders.count; ++i) {
			const list = folders.objectAt(i)
			if (list?.root === folder) names[list.kind] = list.names
		}
		return names
	}

	Instantiator {
		id: folders
		model: kinds.map(kind => ({ root: "control", kind })).concat(kinds.map(kind => ({ root: "target", kind })))

		FolderListModel {
			required property var modelData
			readonly property string root: modelData.root
			readonly property string kind: modelData.kind
			readonly property var names: {
				const names = []
				if (status === FolderListModel.Ready)
					for (let i = 0; i < count; ++i) names.push(get(i, "fileBaseName"))
				return names
			}
			folder: "file://" + Quickshell.shellDir.split("/").map(encodeURIComponent).join("/") + `/${root}/${kind}`
			nameFilters: ["*.qml"]
			showDirs: false
		}
	}
}
