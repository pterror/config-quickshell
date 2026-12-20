import qs.io.search

DeferredPackageSearch {
	settingKey: "dnfPackages"
	settingsLabel: qsTr("DNF packages")
	queryPrefixes: ["pkg", "dnf"]
	manager: "DNF"
	executables: ["dnf5", "dnf"]

	function searchArguments(query: string): list<string> {
		const format = "%{name}\t%{version}-%{release}\t%{arch}\t%{summary}\n";
		return ["-q", "repoquery", "--available", "--latest-limit=1", "--queryformat", format, "--", "*" + query + "*"];
	}

	function packageRows(text: string): var {
		const rows = new Map();
		for (const line of text.split(/\r?\n/)) {
			const [name, version, arch, summary] = line.split("\t");
			if (!name || !arch) continue;
			const reference = name + "." + arch;
			if (!rows.has(reference)) rows.set(reference, packageRow(name, reference, [version, arch, summary ?? ""]));
		}
		return Array.from(rows.values());
	}
}
