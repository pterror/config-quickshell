import QtQuick
import "root:/library/UnitConversion.mjs" as UnitConversion

QtObject {
	id: root

	property string query: ""
	readonly property var conversion: {
		const match = /^([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*([A-Z]{3})\s+(?:in|to|as|=)\s+([A-Z]{3})$/.exec(query.trim());
		return match && Number.isFinite(Number(match[1])) && !UnitConversion.convert(query)
			? { amount: Number(match[1]), base: match[2], quote: match[3] }
			: null;
	}
	readonly property string pair: conversion ? conversion.base + "/" + conversion.quote : ""
	readonly property var result: {
		if (!conversion) return null;
		if (conversion.base === conversion.quote) return formatResult(1, "");
		if (rate) return formatResult(rate.rate, qsTr("Frankfurter · %1").arg(rate.date));
		return {
			icon: "accessories-calculator",
			title: failed ? qsTr("Exchange rate unavailable") : qsTr("Looking up exchange rate…"),
			subtitle: conversion.base + " → " + conversion.quote,
			source: qsTr("Currency"),
		};
	}

	property var rate: null
	property var request: null
	property bool failed: false

	property Timer debounce: Timer {
		interval: 350
		onTriggered: root.fetchRate()
	}

	property Timer timeout: Timer {
		interval: 7000
		onTriggered: {
			root.failed = true;
			root.cancelRequest();
		}
	}

	onPairChanged: {
		debounce.stop();
		cancelRequest();
		rate = null;
		failed = false;
		if (pair && conversion.base !== conversion.quote) debounce.restart();
	}

	Component.onDestruction: cancelRequest()

	function cancelRequest() {
		timeout.stop();
		const active = request;
		request = null;
		active?.abort();
	}

	function formatResult(exchangeRate: real, subtitle: string): var {
		const value = conversion.amount * exchangeRate;
		return {
			icon: "accessories-calculator",
			title: Number.isFinite(value)
				? qsTr("%1 %2").arg(Number(value.toPrecision(10))).arg(conversion.quote)
				: qsTr("Amount out of range"),
			subtitle,
			source: qsTr("Currency"),
		};
	}

	function fetchRate() {
		const xhr = new XMLHttpRequest();
		request = xhr;
		xhr.onreadystatechange = () => {
			if (xhr.readyState !== XMLHttpRequest.DONE || request !== xhr) return;
			timeout.stop();
			request = null;
			try {
				const data = xhr.status === 200 ? JSON.parse(xhr.responseText) : null;
				if (data?.base === conversion.base && data?.quote === conversion.quote
					&& Number.isFinite(data.rate) && data.rate > 0 && /^\d{4}-\d{2}-\d{2}$/.test(data.date))
					rate = data;
				else failed = true;
			} catch (error) {
				failed = true;
			}
		};
		xhr.open("GET", "https://api.frankfurter.dev/v2/rate/" + pair);
		timeout.restart();
		xhr.send();
	}
}
