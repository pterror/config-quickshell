import QtQuick

QtObject {
	id: root

	property string query: ""
	property string apiKey: ""
	readonly property string ticker: LinkSearchProvider.ticker(query)
	readonly property var result: {
		if (!ticker) return null
		const data = lookup.data
		const quote = LinkSearchProvider.stock(query)
		if (!apiKey) {
			quote.subtitle = qsTr("Open Yahoo Finance · Add a quote key in Settings for prices here")
			return quote
		}
		if (!lookup.failed && !data) {
			quote.subtitle = qsTr("Loading quote…")
			return quote
		}

		const price = Number(data?.close)
		if (!data?.close || !Number.isFinite(price) || !data.currency || !data.datetime) {
			quote.subtitle = qsTr("Quote unavailable · Open Yahoo Finance")
			return quote
		}

		const change = Number(data.percent_change)
		const movement = Number.isFinite(change)
			? " (" + (change > 0 ? "+" : "") + change.toFixed(2) + "%)"
			: ""
		quote.title = qsTr("%1 · %2 %3%4").arg(ticker).arg(data.close).arg(data.currency).arg(movement)
		quote.subtitle = [data.name, data.exchange, data.datetime, "Twelve Data"].filter(Boolean).join(" · ")
		quote.icon = "office-chart-line"
		return quote
	}

	property JsonLookup lookup: JsonLookup {
		url: root.ticker && root.apiKey
			? "https://api.twelvedata.com/quote?symbol=" + encodeURIComponent(root.ticker)
			: ""
		headers: root.apiKey ? { Authorization: "apikey " + root.apiKey } : ({})
	}
}
