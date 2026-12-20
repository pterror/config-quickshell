import qs.io.search

DeferredPackageSearch {
	settingKey: "portagePackages"
	settingsLabel: qsTr("Portage packages")
	queryPrefixes: ["pkg", "emerge", "portage"]
	manager: "Portage"
	executables: ["emerge"]

	function searchArguments(query: string): list<string> {
		return ["--color=n", "--searchdesc", "--", query.includes("/") ? "@" + query : query];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const block of text.split(/^\s*\*\s+/m)) {
			const name = /^([\w+.-]+\/[\w+.-]+)(?=\s|$)/.exec(block)?.[1];
			if (!name) continue;
			const version = /^\s*Latest version available:[ \t]*(.*)$/m.exec(block)?.[1]?.trim() ?? "";
			const description = /^\s*Description:[ \t]*(.*)$/m.exec(block)?.[1]?.trim() ?? "";
			rows.push(packageRow(name, name, [version, description]));
		}
		return rows;
	}
}
