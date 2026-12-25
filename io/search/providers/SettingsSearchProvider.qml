import qs
import qs.io
import qs.io.search

LauncherSearchProvider {
	settingKey: "shellSettings"
	settingsLabel: qsTr("Shell settings")
	order: 15

	function search(query: string): list<var> {
		const words = query.toLowerCase().split(/\s+/)
		const terms = ["settings", "shell", "preferences", "configuration", "options"]
		if (!words.every(word => word.length > 1 && terms.some(term => term.startsWith(word)))) return []
		return [{
			icon: "preferences-system",
			iconUrl: Config.iconUrl("flat/settings.svg"),
			title: qsTr("Settings"),
			subtitle: qsTr("Colors, launcher, wallpaper, and the rest of the shell"),
			source: qsTr("Shell"),
			execute: () => SettingsControl.show(),
		}]
	}
}
