import qs.io.search

DeferredPackageSearch {
	settingKey: "flatpakPackages"
	settingsLabel: qsTr("Flatpak packages")
	queryPrefixes: ["pkg", "flatpak"]
	manager: "Flatpak"
	executables: ["flatpak"]

	function searchArguments(query: string): list<string> {
		return ["search", "--columns=application,name,description,version,remotes", "--", query];
	}

	function packageRows(text: string): var {
		const rows = new Map();
		for (const line of text.split(/\r?\n/)) {
			const [id, name, description, version, remotes] = line.split("\t");
			if (!/^[\w-]+(?:\.[\w-]+){2,}$/.test(id) || rows.has(id)) continue;
			rows.set(id, packageRow(name || id, id, [id, version ?? "", description ?? "", remotes ?? ""]));
		}
		return Array.from(rows.values());
	}
}
