import qs.io.search
import "root:/library/Strings.mjs" as Strings

DeferredPackageSearch {
	settingKey: "nixPackages"
	settingsLabel: qsTr("Nix packages")
	queryPrefixes: ["pkg", "nix"]
	manager: "Nix"
	executables: ["nix"]

	function searchArguments(query: string): list<string> {
		const terms = query.split(/\s+/).map(Strings.regExpEscape);
		return ["--extra-experimental-features", "nix-command flakes", "search", "--json", "--", "nixpkgs", ...terms];
	}

	function packageRows(text: string): var {
		const data = JSON.parse(text);
		if (!data || typeof data !== "object" || Array.isArray(data)) throw new Error("Invalid package results");
		return Object.entries(data).map(([path, pkg]) => {
			const attr = path.replace(/^(?:legacyPackages|packages)\.[^.]+\./, "");
			return packageRow(attr, "nixpkgs#" + attr, [pkg.version ?? "", pkg.description ?? ""]);
		});
	}
}
