import QtQuick
import Quickshell
import Quickshell.Io

LauncherSearchProvider {
	id: root
	required property string manager
	required property list<string> executables
	property string indexFile: ""
	scopedOnly: true
	available: executablePath.length > 0

	property string executablePath: ""
	property list<int> emptyExitCodes: []
	property string activeQuery: ""
	property var lastFailure: null
	property var cache: new Map()

	property Process lookup: Process {
		environment: ({ LC_ALL: "C" })
		stdout: StdioCollector { id: output }
		stderr: StdioCollector { id: errors }
		onExited: exitCode => root.finish(exitCode, output.text, errors.text)
		onRunningChanged: if (!running) Qt.callLater(root.checkProcess)
	}

	property Process probe: Process {
		stdout: StdioCollector { id: probeOutput }
		onExited: exitCode => root.executablePath = exitCode === 0 ? probeOutput.text.trim() : ""
	}

	Component.onCompleted: detect()
	onIndexFileChanged: detect()

	function detect() {
		probe.exec([
			"sh", "-c", `
				if [ -n "$1" ] && { [ ! -f "$1" ] || [ ! -r "$1" ]; }; then exit 1; fi
				shift
				for candidate do command -v "$candidate" && exit 0; done
				exit 1
			`,
			"sh", indexFile, ...executables,
		]);
	}

	property Timer timeout: Timer {
		interval: 60000
		onTriggered: {
			root.fail(qsTr("The package search timed out"));
			root.lookup.running = false;
		}
	}

	function start(query: string) {
		if (!enabled || activeQuery || lookup.running) return;
		lastFailure = null;
		activeQuery = query;
		timeout.start();
		lookup.exec([executablePath, ...root.searchArguments(query)]);
	}

	function checkProcess() {
		if (activeQuery && !lookup.running) fail(qsTr("Could not run %1").arg(manager));
	}

	function fail(message: string) {
		timeout.stop();
		lastFailure = { query: activeQuery, message };
		activeQuery = "";
	}

	function finish(exitCode: int, text: string, errorText: string) {
		if (!activeQuery) return;
		const noMatches = emptyExitCodes.includes(exitCode) && !text.trim() && !errorText.trim();
		if (exitCode !== 0 && !noMatches) {
			fail(qsTr("%1 could not complete the package search").arg(manager));
			return;
		}

		try {
			const rows = root.packageRows(text);
			const query = activeQuery;
			rows.sort((a, b) => Number(b.title.toLowerCase().startsWith(query))
				- Number(a.title.toLowerCase().startsWith(query)) || a.title.localeCompare(b.title));
			const next = new Map(cache);
			next.delete(query);
			next.set(query, { rows: rows.slice(0, 50), expiresAt: Date.now() + 5 * 60000 });
			if (next.size > 24) next.delete(next.keys().next().value);
			cache = next;
		} catch (error) {
			fail(qsTr("Could not read the package results"));
			return;
		}
		timeout.stop();
		activeQuery = "";
	}

	function packageRow(title: string, reference: string, details: list<string>): var {
		return {
			icon: "system-software-install",
			title,
			subtitle: details.filter(Boolean).join(" · "),
			source: manager,
			execute: () => { Quickshell.clipboardText = reference; },
		};
	}

	function search(query: string): list<var> {
		if (!query) return [];
		const key = query.toLowerCase().split(/\s+/).join(" ");
		const hit = cache.get(key);
		if (hit && hit.expiresAt > Date.now()) {
			return hit.rows.length ? hit.rows : [{ title: qsTr("No matching packages"), source: manager }];
		}
		if (activeQuery) {
			return [{
				title: activeQuery === key ? qsTr("Searching %1 packages…").arg(manager) : qsTr("Another %1 search is running…").arg(manager),
				source: manager,
			}];
		}
		const failure = lastFailure?.query === key ? lastFailure.message : "";
		return [{
			icon: "system-software-install",
			title: failure ? qsTr("Retry %1 search for “%2”").arg(manager).arg(query) : qsTr("Search %1 packages for “%2”").arg(manager).arg(query),
			subtitle: failure,
			source: manager,
			keepOpen: true,
			execute: () => root.start(key),
		}];
	}
}
