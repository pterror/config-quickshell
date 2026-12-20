import qs.io.search

DeferredPackageSearch {
	settingKey: "apkPackages"
	settingsLabel: qsTr("APK packages")
	queryPrefixes: ["pkg", "apk"]
	manager: "APK"
	executables: ["apk"]

	function searchArguments(query: string): list<string> {
		return ["search", "--verbose", "--description", "--", query];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const match = /^(\S+)-(\d[^\s-]*-r\d+)(?:\s+-\s+(.*))?$/.exec(line);
			if (match) rows.push(packageRow(match[1], match[1], [match[2], match[3] ?? ""]));
		}
		return rows;
	}
}
