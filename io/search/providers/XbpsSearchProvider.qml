import qs.io.search

DeferredPackageSearch {
	settingKey: "xbpsPackages"
	settingsLabel: qsTr("XBPS packages")
	queryPrefixes: ["pkg", "xbps"]
	manager: "XBPS"
	executables: ["xbps-query"]

	function searchArguments(query: string): list<string> {
		return ["-Rs", "--", query];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const match = /^\s*(?:\[[^\]]*\]\s+)?(\S+)-([^\s-]+_\d+)(?:[ \t]+(.*))?$/.exec(line);
			if (match) rows.push(packageRow(match[1], match[1], [match[2], match[3] ?? ""]));
		}
		return rows;
	}
}
