import qs.io.search
import "root:/library/UnitConversion.mjs" as UnitConversion

LauncherSearchProvider {
	settingKey: "unitConversions"
	settingsLabel: qsTr("Unit conversions")
	order: 90
	exclusive: true

	function search(query: string): list<var> {
		const result = UnitConversion.convert(query);
		if (!result) return [];

		return [{
			icon: "accessories-calculator",
			title: `${result.value} ${result.unit}`,
			subtitle: query,
			source: qsTr("Conversion"),
		}];
	}
}
