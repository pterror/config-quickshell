import qs
import qs.io
import qs.io.search

LauncherSearchProvider {
	settingKey: "controlsPage"
	settingsLabel: qsTr("Page for trying controls")
	order: 16

	function search(query: string): list<var> {
		const words = query.toLowerCase().split(/\s+/)
		const terms = ["controls", "toys", "cranks", "try"]
		if (!words.every(word => word.length > 2 && terms.some(term => term.startsWith(word)))) return []
		return [{
			icon: "input-gaming",
			title: qsTr("Try controls"),
			subtitle: qsTr("Cranks, sliders, and games that can drive the shell"),
			source: qsTr("Shell"),
			execute: () => Controls.showPage(),
		}]
	}
}
