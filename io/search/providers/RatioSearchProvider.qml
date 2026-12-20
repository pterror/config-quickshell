import Quickshell
import qs.io.search
import "root:/library/Ratio.mjs" as Ratio

LauncherSearchProvider {
	settingKey: "ratios"
	settingsLabel: qsTr("Ratios")
	order: 80

	function search(query: string): list<var> {
		const result = Ratio.calculate(query);
		if (result === undefined) return [];

		return [{
			icon: "accessories-calculator",
			title: result,
			subtitle: qsTr("Press Enter to copy"),
			source: qsTr("Ratio"),
			execute: () => { Quickshell.clipboardText = result; },
		}];
	}
}
