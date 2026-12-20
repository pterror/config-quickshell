import qs.io.search
import "root:/library/Strings.mjs" as Strings

DeferredPackageSearch {
	settingKey: "guixPackages"
	settingsLabel: qsTr("Guix packages")
	queryPrefixes: ["pkg", "guix"]
	manager: "Guix"
	executables: ["guix"]

	function searchArguments(query: string): list<string> {
		return ["search", "--", ...query.split(/\s+/).map(Strings.regExpEscape)];
	}

	function packageRows(text: string): var {
		const rows = [];
		for (const record of text.split(/\r?\n[ \t]*\r?\n/)) {
			const name = /^name:[ \t]*(\S+)/m.exec(record)?.[1];
			if (!name) continue;
			const version = /^version:[ \t]*(\S+)/m.exec(record)?.[1] ?? "";
			const synopsis = (/^synopsis:[ \t]*(.*(?:\r?\n\+ .*)*)/m.exec(record)?.[1] ?? "")
				.replace(/\r?\n\+ /g, " ").trim();
			rows.push(packageRow(name, version ? `${name}@${version}` : name, [version, synopsis]));
		}
		return rows;
	}
}
