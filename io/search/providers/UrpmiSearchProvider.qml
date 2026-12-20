import qs.io.search

DeferredPackageSearch {
	settingKey: "urpmiPackages"
	settingsLabel: qsTr("URPMI packages")
	queryPrefixes: ["pkg", "urpmi", "urpmq"]
	manager: "URPMI"
	executables: ["urpmq"]
	emptyExitCodes: [1]

	function searchArguments(query: string): list<string> {
		return ["-y", "--", query];
	}

	function packageRows(text: string): var {
		const rows = new Map();
		for (const line of text.split(/\r?\n/)) {
			const name = line.trim();
			if (/^[\w+.-]+$/.test(name) && !rows.has(name)) rows.set(name, packageRow(name, name, []));
		}
		return Array.from(rows.values());
	}
}
