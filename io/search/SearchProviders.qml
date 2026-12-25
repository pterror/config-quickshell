pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs

Singleton {
	id: root

	readonly property list<LauncherSearchProvider> providers: Object.values(instances)
		.sort((a, b) => a.order - b.order || a.settingKey.localeCompare(b.settingKey))
	property var instances: ({})

	FolderListModel {
		id: folder
		folder: "file://" + Quickshell.shellDir.split("/").map(encodeURIComponent).join("/") + "/io/search/providers"
		nameFilters: ["*SearchProvider.qml"]
		showDirs: false
		onStatusChanged: Qt.callLater(root.refresh)
		onCountChanged: Qt.callLater(root.refresh)
	}

	function refresh() {
		if (folder.status !== FolderListModel.Ready) return

		const next = {}
		const keys = new Set()
		for (let i = 0; i < folder.count; ++i) {
			const name = folder.get(i, "fileName")
			let provider = instances[name]
			if (!provider) {
				const component = Qt.createComponent(Qt.resolvedUrl("providers/" + name), Component.PreferSynchronous, root)
				if (component.status === Component.Ready) provider = component.createObject(root)
				if (!provider) console.warn("Could not load launcher search provider", name, component.errorString())
				component.destroy()
			}
			if (!provider) continue
			if (keys.has(provider.settingKey)) {
				console.warn("Duplicate launcher search setting", provider.settingKey, "in", name)
				if (provider !== instances[name]) provider.destroy()
				continue
			}
			keys.add(provider.settingKey)
			next[name] = provider
		}

		const defaults = {}
		for (const provider of Object.values(next)) defaults[provider.settingKey] = provider.enabledByDefault
		Config.addLauncherDefaults(defaults)

		const previous = instances
		instances = next
		for (const name of Object.keys(previous)) {
			if (!next[name]) previous[name].destroy()
		}
	}
}
