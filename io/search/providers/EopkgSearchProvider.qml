import qs.io.search
import "root:/library/Strings.mjs" as Strings

DeferredPackageSearch {
	settingKey: "eopkgPackages"
	settingsLabel: qsTr("Eopkg packages")
	queryPrefixes: ["pkg", "eopkg"]
	manager: "Eopkg"
	executables: ["eopkg"]

	function searchArguments(query: string): list<string> {
		return ["--no-color", "search", "--", Strings.regExpEscape(query)];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const match = /^\s*([\w+.-]+)\s+-\s+(.*)$/.exec(line);
			if (match) rows.push(packageRow(match[1], match[1], [match[2]]));
		}
		return rows;
	}
}
