import QtQuick

QtObject {
	id: root

	property string query: ""
	property string defaultCity: ""
	readonly property var match: /^(weather|location)(?:\s+(.+))?$/i.exec(query.trim())
	readonly property bool showWeather: match?.[1].toLowerCase() === "weather"
	readonly property string city: match ? (match[2] || defaultCity).trim() : ""
	readonly property string attribution: city ? "wttr.in" : qsTr("Approximate location from your IP · wttr.in")
	readonly property var result: {
		if (!match) return null
		if (lookup.failed) return row(qsTr("Lookup unavailable"), attribution)
		if (!lookup.data) return row(qsTr("Looking up %1…").arg(city || qsTr("approximate location")), attribution)

		const area = lookup.data.nearest_area?.[0]
		const name = city || [area?.areaName?.[0]?.value, area?.country?.[0]?.value].filter(Boolean).join(", ")
		if (!showWeather) {
			if (!area || !name) return row(qsTr("Location unavailable"), attribution)

			const latitude = parseFloat(area.latitude)
			const longitude = parseFloat(area.longitude)
			const coordinates = city && Number.isFinite(latitude) && Number.isFinite(longitude)
				? qsTr("%1°, %2°").arg(latitude.toFixed(2)).arg(longitude.toFixed(2))
				: ""
			return row(name, [coordinates, attribution].filter(Boolean).join(" · "))
		}

		const current = lookup.data.current_condition?.[0]
		const temperature = parseFloat(current?.temp_C)
		if (!Number.isFinite(temperature)) return row(qsTr("Weather unavailable"), attribution)

		const conditions = current.weatherDesc?.[0]?.value
		const headline = [qsTr("%1 °C").arg(temperature), conditions].filter(Boolean).join(" · ")
		const today = lookup.data.weather?.[0]
		const low = parseFloat(today?.mintempC)
		const high = parseFloat(today?.maxtempC)
		const range = Number.isFinite(low) && Number.isFinite(high)
			? qsTr("Today %1–%2 °C").arg(low).arg(high)
			: ""
		return row(headline, [name, range, attribution].filter(Boolean).join(" · "))
	}

	property JsonLookup lookup: JsonLookup {
		url: root.match ? "https://wttr.in/" + encodeURIComponent(root.city) + "?format=j1" : ""
	}

	function row(title: string, subtitle: string): var {
		return {
			title, subtitle,
			icon: showWeather ? "weather-few-clouds" : "mark-location",
			source: showWeather ? qsTr("Weather") : qsTr("Location"),
		}
	}
}
