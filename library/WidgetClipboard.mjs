// Copied widgets and clock fields as text for the clipboard. Whatever is pasted may come from
// anywhere, so `decode` builds its result from the values it knows and drops the rest.

const maxLength = 256 * 1024
const maxItems = 100

const bool = value => typeof value === "boolean" ? value : undefined
const number = (min, max) => value =>
	typeof value === "number" && Number.isFinite(value) ? Math.max(min, Math.min(max, value)) : undefined
const text = length => value => typeof value === "string" ? value.slice(0, length) : undefined
const oneOf = (...values) => value => values.includes(value) ? value : undefined
const matching = pattern => value => typeof value === "string" && pattern.test(value) ? value : undefined
const list = (read, max = maxItems) => value =>
	Array.isArray(value) ? value.slice(0, max).map(read).filter(item => item !== undefined) : undefined
const map = readers => value => {
	if (typeof value !== "object" || value === null || Array.isArray(value)) return undefined
	const result = {}
	for (const key of Object.keys(readers)) {
		const read = Object.prototype.hasOwnProperty.call(value, key) ? readers[key](value[key]) : undefined
		if (read !== undefined) result[key] = read
	}
	return result
}

const color = matching(/^(?:#(?:[\da-f]{6}|[\da-f]{8})|style(?:\.[a-z]\w{0,40}){1,3}|)$/i)
// Settings fields used to save sizes as text.
const size = value => value === "" ? value : number(1, 400)(typeof value === "string" ? Number(value) : value)
const coordinate = number(-100000, 100000)

const place = value => Array.isArray(value) && value.length === 2 && value.every(Number.isFinite)
	? value.map(number(0, 1)) : undefined
const field = value => {
	const result = map({
		type: oneOf("time", "date", "zone", "label", "text"),
		pattern: text(100), format: text(20), alias: text(500), text: text(500),
		color, size, at: place,
	})(value)
	return result?.type ? result : undefined
}

const parts = value => {
	if (typeof value !== "object" || value === null || Array.isArray(value)) return undefined
	const result = {}
	for (const key of Object.keys(value).slice(0, maxItems)) {
		const style = /^[a-z]\w{0,40}$/i.test(key) ? map({ color, size })(value[key]) : undefined
		if (style && Object.keys(style).length) result[key] = style
	}
	return result
}

// A setting missing here gets lost when a widget is copied and pasted.
const settings = map({
	textSize: size, textColor: color, panelColor: color, parts,
	timeZone: matching(/^(?!.*\.\.)(?:[A-Za-z][\w+\-]*(?:\/[\w+\-]+)*)?$/),
	alignment: oneOf("left", "center", "right"),
	clockRows: list(list(field)),
	displayTemplate: text(2000), label: text(500), format: oneOf("system", "12h", "24h", "custom"),
	timePattern: text(100), datePattern: text(100), dateFormat: oneOf("off", "short", "long", "iso", "custom", "system"),
	showSeconds: bool, showDate: bool, showZoneLabel: bool,
	showCpu: bool, showIo: bool, showMemory: bool,
	showApplication: bool, lowercase: bool,
	mode: oneOf("active", "query", "window"), query: text(500), windowKey: text(2000), live: bool, showTitle: bool,
	workspaces: value => Array.isArray(value) ? list(value => text(200)(String(value)))(value) : text(500)(value),
	showSpecial: bool, currentOnly: bool,
	iconSize: size,
})

const widget = map({
	type: text(100),
	x: coordinate, y: coordinate, width: number(20, 100000), height: number(20, 100000), scale: number(0.1, 20),
	lapRowsAtResize: number(0, 4),
	settings,
})

// A list loaded from config.json isn't an Array until it has been through JSON.
const plain = value => JSON.parse(JSON.stringify(value))

export function encodeWidgets(widgets) {
	return JSON.stringify({ quickshellWidgets: plain(widgets).map(widget) }, null, 2)
}

export function encodeFields(fields) {
	return JSON.stringify({ quickshellClockFields: plain(fields).map(field) }, null, 2)
}

// Returns { widgets } or { fields }, or null if the text holds neither. `isAllowed` tells whether
// widgets of a type can be added.
export function decode(content, isAllowed) {
	if (typeof content !== "string" || content.length > maxLength || !/^\s*\{/.test(content)) return null
	let data
	try {
		data = JSON.parse(content)
	} catch (error) {
		return null
	}
	const widgets = (list(widget)(data.quickshellWidgets) ?? []).filter(widget => widget.type && isAllowed(widget.type))
	if (widgets.length) return { widgets }
	const fields = list(field)(data.quickshellClockFields) ?? []
	return fields.length ? { fields } : null
}
