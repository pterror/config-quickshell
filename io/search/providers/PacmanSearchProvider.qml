import qs.io.search
import "root:/library/Strings.mjs" as Strings

DeferredPackageSearch {
	settingKey: "pacmanPackages"
	settingsLabel: qsTr("Pacman packages")
	queryPrefixes: ["pkg", "pacman"]
	manager: "Pacman"
	executables: ["pacman"]
	emptyExitCodes: [1]

	function searchArguments(query: string): list<string> {
		return ["--color", "never", "-Ss", "--", ...query.split(/\s+/).map(Strings.regExpEscape)];
	}

	function packageRows(text: string): var {
		const rows = [];
		const lines = text.split(/\r?\n/);
		for (let i = 0; i < lines.length; ++i) {
			const match = /^(\S+)\/(\S+)\s+(\S+)/.exec(lines[i]);
			if (!match) continue;
			const [, repo, name, version] = match;
			const description = /^\s/.test(lines[i + 1] ?? "") ? lines[++i].trim() : "";
			rows.push(packageRow(name, repo + "/" + name, [version, repo, description]));
		}
		return rows;
	}
}
