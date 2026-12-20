import qs.io.search

DeferredPackageSearch {
	settingKey: "snapPackages"
	settingsLabel: qsTr("Snap packages")
	queryPrefixes: ["pkg", "snap"]
	manager: "Snap"
	executables: ["snap"]

	function searchArguments(query: string): list<string> {
		return ["find", "--color=never", "--unicode=never", "--", query];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const match = /^([a-z0-9-]+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(.+)$/.exec(line);
			if (!match) continue;
			const [, name, version, publisher, notes, summary] = match;
			rows.push(packageRow(name, name, [version, publisher, notes === "-" ? "" : notes, summary]));
		}
		return rows;
	}
}
