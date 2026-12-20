import qs
import qs.io.search

DeferredPackageSearch {
	settingKey: "slackpkgPackages"
	settingsLabel: qsTr("Slackware packages")
	queryPrefixes: ["pkg", "slackpkg"]
	manager: "Slackware"
	executables: ["cat"]
	indexFile: Config.launcher.slackpkgIndex ?? "/var/lib/slackpkg/CHECKSUMS.md5"

	function searchArguments(query: string): list<string> {
		return ["--", indexFile];
	}

	function packageRows(text: string): var {
		const rows = new Map();
		const terms = activeQuery.split(/\s+/);
		for (const line of text.split(/\r?\n/)) {
			const match = /^[0-9a-f]{32}\s+\*?(\S*\/)([^/\s]+)-([^-\/\s]+)-([^-\/\s]+)-([^-\/\s]+)\.t[bgxl]z$/i.exec(line);
			if (!match || /(?:^|\/)source\//.test(match[1])) continue;
			const [, directory, name, version, arch, build] = match;
			if (!terms.every(term => name.toLowerCase().includes(term))) continue;
			const reference = `${name}-${version}-${arch}-${build}`;
			if (!rows.has(reference)) rows.set(reference, packageRow(name, reference, [`${version}-${build}`, arch, directory]));
		}
		return Array.from(rows.values());
	}
}
