import qs.io.search

DeferredPackageSearch {
	settingKey: "zypperPackages"
	settingsLabel: qsTr("Zypper packages")
	queryPrefixes: ["pkg", "zypper"]
	manager: "Zypper"
	executables: ["zypper"]

	function searchArguments(query: string): list<string> {
		return ["--terse", "--non-interactive", "--no-refresh", "--ignore-unknown", "search", "--type", "package", "--", query];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const [, name, summary, type] = line.split("|").map(field => field.trim());
			if (name && type === "package") rows.push(packageRow(name, name, [summary]));
		}
		return rows;
	}
}
