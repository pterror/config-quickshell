import qs.io.search
import "root:/library/Strings.mjs" as Strings

DeferredPackageSearch {
	settingKey: "aptPackages"
	settingsLabel: qsTr("APT packages")
	queryPrefixes: ["pkg", "apt"]
	manager: "APT"
	executables: ["apt-cache"]

	function searchArguments(query: string): list<string> {
		return ["search", "--", ...query.split(/\s+/).map(Strings.regExpEscape)];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const line of text.split(/\r?\n/)) {
			const match = /^(\S+) - (.*)$/.exec(line);
			if (match) rows.push(packageRow(match[1], match[1], [match[2]]));
		}
		return rows;
	}
}
