pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
	id: root

	readonly property var tlds: new Set(tldFile.text().split(/\r?\n/)
		.filter(label => /^[A-Z0-9-]+$/.test(label))
		.map(label => label.toLowerCase()))

	// From https://data.iana.org/TLD/tlds-alpha-by-domain.txt
	FileView {
		id: tldFile
		path: Config.url("data/iana-tlds.txt")
		watchChanges: true
		onFileChanged: reload()
	}

	function ticker(query: string): string {
		const match = /^(?:\$|stock\s+)([a-z][a-z0-9]{0,9}(?:[.-][a-z0-9]{1,6})?)$/i.exec(query);
		return match ? match[1].toUpperCase() : "";
	}

	function stock(query: string): var {
		const symbol = ticker(query);
		if (!symbol) return null;
		return {
			title: symbol,
			subtitle: qsTr("Open quote in Yahoo Finance"),
			icon: "internet-web-browser",
			source: qsTr("Stock"),
			execute: () => Qt.openUrlExternally("https://finance.yahoo.com/quote/" + encodeURIComponent(symbol) + "/"),
		};
	}

	function domainSuggestions(query: string): list<var> {
		if (!/^[a-z0-9-]{3,126}$/i.test(query)) return [];
		const word = query.toLowerCase();
		const results = [];
		for (let i = 1; i < word.length; ++i) {
			if (!tlds.has(word.slice(i))) continue;
			const suggestion = domain(word.slice(0, i) + "." + word.slice(i));
			if (suggestion) results.push(suggestion);
		}
		return results;
	}

	function domain(query: string): var {
		const hostname = query.toLowerCase().replace(/\.$/, "");
		const labels = hostname.split(".");
		if (hostname.length > 253 || labels.length < 2 || !tlds.has(labels[labels.length - 1])
			|| !labels.every(label => /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(label)))
			return null;

		return {
			title: hostname,
			subtitle: qsTr("Open in browser"),
			icon: "internet-web-browser",
			source: qsTr("Domain"),
			execute: () => Qt.openUrlExternally("https://" + hostname),
		};
	}
}
