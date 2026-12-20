const fieldTypes = ["time", "date", "zone", "label", "text"]

export function readClockRows(settings) {
	if (Array.isArray(settings.clockRows)) {
		const saved = settings.clockRows.filter(Array.isArray).map(row =>
			row.filter(field => field && fieldTypes.includes(field.type)))
		if (saved.length && saved.some(row => row.length)) return saved
	}

	const legacy = settings.displayTemplate ?? ""
	if (legacy.trim()) return legacy.split("\n").map(readLegacyRow)

	const rows = []
	if (settings.label?.trim()) rows.push([{ type: "label" }])
	rows.push([{ type: "time" }])
	if (settings.showDate ?? ((settings.dateFormat ?? "off") !== "off")) rows.push([{ type: "date" }])
	if (settings.showZoneLabel ?? !!settings.timeZone) rows.push([{ type: "zone" }])
	return rows
}

function readLegacyRow(line) {
	const tokens = /\{\{|\}\}|\{(time|date|zone|label)(?::([^{}\n]*))?\}/g
	const fields = []
	let text = ""
	let start = 0
	let match
	while ((match = tokens.exec(line)) !== null) {
		text += line.slice(start, match.index)
		start = tokens.lastIndex
		if (!match[1]) {
			text += match[0][0]
			continue
		}
		if (text) fields.push({ type: "text", text })
		fields.push(match[2] ? { type: match[1], pattern: match[2] } : { type: match[1] })
		text = ""
	}
	text += line.slice(start)
	if (text || !fields.length) fields.push({ type: "text", text })
	return fields
}

export function removeClockField(rows, rowIndex, fieldIndex) {
	const next = rows.map(row => row.slice())
	const row = next[rowIndex]
	takeField(row, fieldIndex)
	if (!row.length) next.splice(rowIndex, 1)
	return next
}

export function moveClockField(rows, rowIndex, fieldIndex, targetRow, targetField, newRow) {
	const next = rows.map(row => row.slice())
	const source = next[rowIndex]
	const field = source[fieldIndex]
	if (!field || targetRow < 0 || targetRow > rows.length || (!newRow && targetRow === rows.length)) return rows

	if (field.type !== "text" && rowIndex === targetRow && !newRow) {
		const slots = source.map((item, index) => item.type === "text" ? -1 : index).filter(index => index >= 0)
		const fields = slots.map(index => source[index])
		fields.splice(slots.indexOf(fieldIndex), 1)
		fields.splice(slots.filter(index => index !== fieldIndex && index < targetField).length, 0, field)
		slots.forEach((index, slot) => { source[index] = fields[slot] })
		return next
	}

	takeField(source, fieldIndex)
	if (newRow) {
		next.splice(targetRow, 0, [field])
	} else {
		const destination = next[targetRow]
		const index = targetField - (rowIndex === targetRow && fieldIndex < targetField ? 1 : 0)
		const insertion = [field]
		if (field.type !== "text") {
			if (destination[index - 1] && destination[index - 1].type !== "text") insertion.unshift({ type: "text", text: " " })
			if (destination[index] && destination[index].type !== "text") insertion.push({ type: "text", text: " " })
		}
		destination.splice(index, 0, ...insertion)
	}
	if (!source.length) next.splice(newRow && targetRow <= rowIndex ? rowIndex + 1 : rowIndex, 1)
	return next
}

function takeField(row, index) {
	const separator = field => field?.type === "text" && /^[\s·|,–—/]+$/.test(field.text)
	const clockField = field => field && field.type !== "text"
	const before = clockField(row[index]) && separator(row[index - 1]) && clockField(row[index - 2])
	const after = clockField(row[index]) && separator(row[index + 1]) && clockField(row[index + 2])
	row.splice(index - (before ? 1 : 0), before || after ? 2 : 1)
}
