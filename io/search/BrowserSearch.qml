import QtQuick
import qs

LauncherSearchProvider {
	required property string engine
	required property string enginePrefix
	required property string searchUrl
	queryPrefixes: (Config.launcher.webSearchEngine ?? "ddg") === enginePrefix ? ["web", enginePrefix] : [enginePrefix]
	scopedOnly: true

	function search(query: string): list<var> {
		if (!query) return [];
		return [{
			icon: "internet-web-browser",
			title: qsTr("Search %1 for “%2”").arg(engine).arg(query),
			source: engine,
			execute: () => Qt.openUrlExternally(searchUrl + encodeURIComponent(query)),
		}];
	}
}
