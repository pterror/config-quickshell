// A clock is a list of lines, { fields, at }. `at` is null for a line in the column, or the
// place of a free one as fractions (0 to 1) of the room left around it in the widget.
//
// A field is one token such as `hh` or `ddd` ({ type: "time" | "date", pattern }), a time zone
// ({ type: "zone", format }), the clock's label ({ type: "label" }), or { type: "text", text }.
// Text with only spaces and punctuation separates the other fields and isn't moved by itself.
// Any field can have its own `color` and `size`.
//
// `settings.clockRows` holds the lines as arrays of fields, with `at` on a line's first field.

const fieldTypes = ["time", "date", "zone", "label", "text"]
const zoneTokens = { t: "abbreviation", tt: "offset", ttt: "offset", tttt: "full" }
const tokenTypes = {
	h: "time", hh: "time", H: "time", HH: "time", m: "time", mm: "time", s: "time", ss: "time",
	AP: "time", ap: "time",
	d: "date", dd: "date", ddd: "date", dddd: "date", M: "date", MM: "date", MMM: "date", MMMM: "date",
	yy: "date", yyyy: "date",
}
// Familiar from other programs' formats.
const aliases = { DD: "dd", YY: "yy", YYYY: "yyyy" }

export function readClockLines(settings, systemFormats) {
	return readRows(settings).map(row => {
		const line = { fields: [], at: readPlace(row[0]) }
		for (const field of row) line.fields.push(...readField(field, settings, systemFormats))
		// A time on a line of its own used to be large even with words in its pattern.
		if (row.length === 1 && row[0].type === "time" && !line.fields.every(field => isSeparator(field) || field.type === "time"))
			line.fields = line.fields.map(field => field.size ? field : Object.assign({}, field, { size: 22 }))
		return line
	})
}

export function writeClockRows(lines) {
	return lines.map(line => line.fields.map((field, index) => {
		const saved = Object.assign({}, field)
		delete saved.at
		if (index === 0 && line.at) saved.at = [line.at.x, line.at.y].map(value => Math.round(value * 10000) / 10000)
		return saved
	}))
}

function readRows(settings) {
	if (Array.isArray(settings.clockRows)) {
		const saved = settings.clockRows.filter(Array.isArray).map(row =>
			row.filter(field => field && fieldTypes.includes(field.type)))
		if (saved.length && saved.some(row => row.length)) return saved
	}

	const legacy = String(settings.displayTemplate ?? "")
	if (legacy.trim()) return legacy.split("\n").map(readTemplateRow)

	const rows = []
	if (String(settings.label ?? "").trim()) rows.push([{ type: "label" }])
	rows.push([{ type: "time" }])
	if (settings.showDate ?? ((settings.dateFormat ?? "off") !== "off")) rows.push([{ type: "date" }])
	if (settings.showZoneLabel ?? !!settings.timeZone) rows.push([{ type: "zone" }])
	return rows
}

function readPlace(field) {
	const at = field?.at
	if (!Array.isArray(at) || !at.slice(0, 2).every(Number.isFinite) || at.length < 2) return null
	return { x: Math.max(0, Math.min(1, at[0])), y: Math.max(0, Math.min(1, at[1])) }
}

function readTemplateRow(line) {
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

// Splits a saved time or date into its tokens.
function readField(field, settings, systemFormats) {
	if (field.type === "text") return splitText(String(field.text ?? "")).map(text => styled({ type: "text", text }, field))
	if (field.type !== "time" && field.type !== "date") {
		const next = Object.assign({}, field)
		delete next.at
		return [next]
	}
	const pattern = String(field.pattern || "") || (field.type === "time"
		? timePattern(field, settings, systemFormats) : datePattern(field, settings, systemFormats))
	return readQtPattern(pattern, field.type).map(part => styled(part, field))
}

function timePattern(field, settings, systemFormats) {
	const seconds = settings.showSeconds === true
	if (field.format === "system") return systemFormats.shortTime
	if (settings.format === "custom") return String(settings.timePattern ?? "").trim() || "HH:mm:ss"
	if (settings.format === "12h") return seconds ? "h:mm:ss AP" : "h:mm AP"
	if (settings.format === "24h") return seconds ? "HH:mm:ss" : "HH:mm"
	// The system's long format ends in the local time zone, even for a clock in another one.
	return seconds ? systemFormats.longTime.replace(/\s*t+/g, "") : systemFormats.shortTime
}

function datePattern(field, settings, systemFormats) {
	const format = field.format || settings.dateFormat
	if (format === "custom") return String(settings.datePattern ?? "").trim() || "ddd, d MMM"
	if (format === "iso") return "yyyy-MM-dd"
	return format === "long" ? systemFormats.longDate : systemFormats.shortDate
}

function styled(field, style) {
	const next = Object.assign({}, field)
	if (style.color !== undefined) next.color = style.color
	if (style.size !== undefined) next.size = style.size
	return next
}

// Reads a pattern the way Qt does, where every letter that can be a token is one.
function readQtPattern(pattern, type) {
	const fields = []
	let text = ""
	const flush = () => {
		if (text) fields.push(...splitText(text).map(text => ({ type: "text", text })))
		text = ""
	}
	let index = 0
	while (index < pattern.length) {
		if (pattern[index] === "'") {
			const quoted = readQuoted(pattern, index)
			text += quoted.text
			index = quoted.end
			continue
		}
		const match = /^(?:dddd|ddd|dd|d|MMMM|MMM|MM|M|yyyy|yy|hh?|HH?|mm?|ss?|[Aa][Pp]|[Aa]|t{1,4})/.exec(pattern.slice(index, index + 4))
		const token = match ? tokenField(/^a/i.test(match[0]) ? (match[0] === "a" || match[0] === "ap" ? "ap" : "AP") : match[0]) : null
		if (token && (token.type === type || token.type === "zone" && type === "time")) {
			flush()
			fields.push(token)
			index += match[0].length
		} else {
			text += pattern[index]
			++index
		}
	}
	flush()
	return fields
}

// A quote that is never closed stands for itself.
function readQuoted(pattern, start) {
	if (pattern[start + 1] === "'") return { text: "'", end: start + 2 }
	let text = ""
	for (let index = start + 1; index < pattern.length; ++index) {
		if (pattern[index] !== "'") text += pattern[index]
		else if (pattern[index + 1] === "'") {
			text += "'"
			++index
		} else return { text, end: index + 1 }
	}
	return { text: "'", end: start + 1 }
}

function tokenField(token) {
	const pattern = aliases[token] ?? token
	if (zoneTokens[pattern]) return { type: "zone", format: zoneTokens[pattern] }
	return tokenTypes[pattern] ? { type: tokenTypes[pattern], pattern } : null
}

function isLetter(character) {
	if (!character) return false
	const code = character.charCodeAt(0)
	if (code < 0x80) return /[A-Za-z]/.test(character)
	return code >= 0xc0 && code !== 0xd7 && code !== 0xf7 && !(code >= 0x2000 && code <= 0x2bff)
		&& !(code >= 0x3000 && code <= 0x3020) && !(code >= 0xff00 && code <= 0xff20)
}

function isWordCharacter(character) {
	return isLetter(character) || /[0-9_]/.test(character ?? "")
}

export function isSeparator(field) {
	return field?.type === "text" && /^[\s!-\/:-@[-`{-~\u00a0-\u00bf\u2010-\u2027\u2030-\u205e]*$/.test(field.text)
}

// Separates the punctuation and spaces around a text from the text itself.
function splitText(text) {
	const separator = text => isSeparator({ type: "text", text })
	if (separator(text)) return text ? [text] : []
	let start = 0
	let end = text.length
	while (separator(text[start])) ++start
	while (separator(text[end - 1])) --end
	return [text.slice(0, start), text.slice(start, end), text.slice(end)].filter(Boolean)
}

// Reads what the user typed, one line of fields per line of text. A run of letters is a token
// only when all of it is one, or when it is several written together, as in `yyyyMMdd`.
// `known` lists { text, fields } for text that stands for fields without a token.
export function parsePattern(pattern, known = []) {
	return pattern.split("\n").map(line => parseLine(line, known))
}

function parseLine(line, known) {
	const fields = []
	let text = ""
	const flush = () => {
		if (text) fields.push(...splitText(text).map(text => ({ type: "text", text })))
		text = ""
	}
	const push = next => {
		flush()
		fields.push(...next)
	}
	const candidates = known.filter(entry => entry.text).sort((a, b) => b.text.length - a.text.length)
	let index = 0
	while (index < line.length) {
		const start = index
		const entry = candidates.find(entry => line.startsWith(entry.text, start)
			&& !(isWordCharacter(entry.text[0]) && isWordCharacter(line[start - 1]))
			&& !(isWordCharacter(entry.text[entry.text.length - 1]) && isWordCharacter(line[start + entry.text.length])))
		if (entry) {
			push(entry.fields)
			index += entry.text.length
			continue
		}
		if (line[index] === "'") {
			const quoted = readQuoted(line, index)
			text += quoted.text
			index = quoted.end
			continue
		}
		if (!isWordCharacter(line[index])) {
			text += line[index]
			++index
			continue
		}
		while (isWordCharacter(line[index])) ++index
		const run = line.slice(start, index)
		const afterTime = !text.trim() && fields.filter(field => !isSeparator(field)).pop()?.type === "time"
		const tokens = readRun(run, afterTime)
		// `hh'h'` quotes the second h, but the quote in `o'clock` belongs to the word.
		const quotes = line[index] === "'" && readQuoted(line, index).end > index + 1
		if (tokens && (line[index] !== "'" || quotes)) {
			push(tokens)
			continue
		}
		text += run
		if (line[index] === "'" && isLetter(line[index + 1])) {
			while (line[index] === "'" && isLetter(line[index + 1]) || isWordCharacter(line[index])) {
				text += line[index]
				++index
			}
		}
	}
	flush()
	return fields
}

function readRun(run, afterTime) {
	// On their own these are words, as in "have a nice day".
	if (run === "a" || run === "A") return afterTime ? [tokenField(run === "a" ? "ap" : "AP")] : null
	const single = tokenField(run)
	if (single) return [single]
	const groups = run.match(/yyyy|YYYY|yy|YY|MMMM|MMM|MM|dddd|ddd|dd|DD|HH|hh|mm|ss|AP|ap|T/g) ?? []
	if (groups.join("") !== run) return null
	const joined = groups.every((group, index) => group === "T"
		? /^(?:dd|DD)$/.test(groups[index - 1] ?? "") && /^(?:HH|hh)$/.test(groups[index + 1] ?? "")
		: group[0] !== groups[index - 1]?.[0])
	return joined ? groups.map(group => group === "T" ? { type: "text", text: "T" } : tokenField(group)) : null
}

// The text to edit a line as, and what `parsePattern` needs to read it back into the same fields.
// `literal` gives the text a field shows, for fields without a token.
export function linePattern(fields, literal) {
	const known = []
	const chunk = (field, quoted) => {
		if (field.type === "time" || field.type === "date") return field.pattern
		if (field.type === "text") return quoted && !isSeparator(field) || field.text.includes("'") && quoted
			? "'" + field.text.replace(/'/g, "''") + "'" : field.text
		if (field.type === "zone" && !field.alias) {
			if (!field.format || field.format === "full") return "tttt"
			if (field.format === "offset") return "ttt"
			if (field.format === "abbreviation") return "t"
		}
		const text = literal(field)
		if (!known.some(entry => entry.text === text)) known.push({ text, fields: [field] })
		return text
	}
	const wanted = signature(fields)
	for (const quoted of [false, true]) {
		const text = fields.map(field => chunk(field, quoted)).join("")
		if (!text.includes("\n") && signature(parseLine(text, known)) === wanted) return { text, known }
	}
	const text = fields.map(field => chunk(field, false)).join("")
	return { text, known: text.includes("\n") ? known : known.concat([{ text, fields }]) }
}

function fieldSignature(field) {
	const { type, pattern, text, alias } = field
	return JSON.stringify([type, pattern ?? "", text ?? "", alias ?? "",
		type === "zone" && !alias ? field.format || "full" : ""])
}

function signature(fields) {
	return mergeText(fields.map(field => styled(field.type === "text" ? { type: "text", text: field.text } : field, {})), () => true)
		.map(fieldSignature).join()
}

function mergeText(fields, matches) {
	const merged = []
	for (const field of fields) {
		const last = merged[merged.length - 1]
		if (last?.type === "text" && field.type === "text" && matches(last, field))
			merged[merged.length - 1] = Object.assign({}, last, { text: last.text + field.text })
		else merged.push(field)
	}
	return merged
}

function fieldKind(field) {
	if (field.type === "text") return isSeparator(field) ? "separator" : "text"
	if (field.type === "zone") return "zone"
	if (field.type === "label") return "text"
	const letter = field.pattern[0]
	if (letter === "d") return field.pattern.length > 2 ? "weekday" : "day"
	return letter === "M" ? "month" : letter.toLowerCase()
}

// Gives the fields of an edited line the styles, and the links to settings, they had before.
// New text takes the style of what it was typed after, as in a text editor.
export function keepStyles(before, after) {
	const split = fields => {
		const units = []
		for (const field of fields) {
			if (field.type !== "text") units.push(field)
			else for (const text of field.text.match(/\s+|\S+/g) ?? [])
				for (const part of splitText(text)) units.push(styled({ type: "text", text: part }, field))
		}
		return units
	}
	const old = split(before)
	const next = split(after)
	const oldNames = old.map(fieldSignature)
	const names = next.map(fieldSignature)

	const lengths = Array.from({ length: old.length + 1 }, () => new Array(next.length + 1).fill(0))
	for (let i = old.length - 1; i >= 0; --i)
		for (let j = next.length - 1; j >= 0; --j)
			lengths[i][j] = oldNames[i] === names[j] ? lengths[i + 1][j + 1] + 1 : Math.max(lengths[i + 1][j], lengths[i][j + 1])

	const result = new Array(next.length).fill(null)
	let gapOld = []
	let gapNew = []
	const closeGap = () => {
		for (const j of gapNew) {
			const match = gapOld.findIndex(i => fieldKind(old[i]) === fieldKind(next[j]))
			if (match >= 0) result[j] = styled(next[j], old[gapOld.splice(match, 1)[0]])
		}
		gapOld = []
		gapNew = []
	}
	let i = 0
	let j = 0
	while (i < old.length || j < next.length) {
		if (i < old.length && j < next.length && oldNames[i] === names[j]) {
			closeGap()
			result[j++] = old[i++]
		} else if (j >= next.length || i < old.length && lengths[i + 1][j] >= lengths[i][j + 1]) gapOld.push(i++)
		else gapNew.push(j++)
	}
	closeGap()

	for (let index = 0; index < result.length; ++index)
		if (!result[index] && result[index - 1]) result[index] = styled(next[index], result[index - 1])
	for (let index = result.length - 1; index >= 0; --index)
		if (!result[index]) result[index] = styled(next[index], result[index + 1] ?? {})

	const merged = mergeText(result, (a, b) => a.color === b.color && a.size === b.size)
	const fields = []
	for (const field of merged) {
		if (field.type !== "text") fields.push(field)
		else fields.push(...splitText(field.text).map(text => Object.assign({}, field, { text })))
	}
	return fields
}

// The size in points of the fields on a line that don't have their own.
export function defaultSize(fields, textSize) {
	const content = fields.filter(field => !isSeparator(field))
	const times = content.filter(field => field.type === "time").length
	if (!times) return textSize
	return times === content.length ? 22 : 16
}

function copyLines(lines) {
	return lines.map(line => ({ fields: line.fields.map(field => Object.assign({}, field)), at: line.at }))
}

// Writes down the sizes the fields have now, wherever a change to their line would alter them.
function keepSizes(lines, sizes, textSize) {
	for (const line of lines) {
		const size = defaultSize(line.fields, textSize)
		for (const field of line.fields)
			if (field.size === undefined && sizes.has(field) && sizes.get(field) !== size) field.size = sizes.get(field)
	}
}

function fieldSizes(lines, textSize) {
	const sizes = new Map()
	for (const line of lines) {
		const size = defaultSize(line.fields, textSize)
		for (const field of line.fields) sizes.set(field, size)
	}
	return sizes
}

// Takes a field out along with the separators that only it needed.
function takeField(line, field) {
	// An earlier field may have taken this one along.
	if (!line) return
	const { fields } = line
	const index = fields.indexOf(field)
	if (index < 0) return
	const isContent = field => !isSeparator(field)
	let before = index - 1
	while (before >= 0 && !isContent(fields[before])) --before
	let after = index + 1
	while (after < fields.length && !isContent(fields[after])) ++after
	if (isSeparator(field)) fields.splice(index, 1)
	else if (before < 0) fields.splice(0, after)
	else if (after >= fields.length) fields.splice(before + 1)
	else fields.splice(before + 1, index - before)
}

function resolve(lines, keys) {
	return keys.map(key => lines[key.line]?.fields[key.index]).filter(Boolean)
}

function locate(lines, fields) {
	const keys = []
	lines.forEach((line, lineIndex) => line.fields.forEach((field, index) => {
		if (fields.includes(field)) keys.push({ line: lineIndex, index })
	}))
	return keys
}

// Returns { lines, keys } with the fields at `keys` removed, or null if that would leave none.
export function removeFields(lines, keys, textSize) {
	const next = copyLines(lines)
	const sizes = fieldSizes(next, textSize)
	const removed = resolve(next, keys)
	for (const line of next)
		for (const field of removed.filter(field => line.fields.includes(field))) takeField(line, field)
	const kept = next.filter(line => line.fields.some(field => !isSeparator(field)))
	if (!kept.length) return null
	keepSizes(kept, sizes, textSize)
	return { lines: kept, keys: [] }
}

// The fields at `keys` with what separates them, as one line.
export function copyFields(lines, keys) {
	const snippet = []
	let last = null
	for (const key of keys.slice().sort((a, b) => a.line - b.line || a.index - b.index)) {
		const field = lines[key.line]?.fields[key.index]
		if (!field) continue
		if (last) {
			const between = last.line === key.line ? lines[key.line].fields.slice(last.index + 1, key.index) : []
			if (last.line !== key.line || between.some(field => !isSeparator(field))) snippet.push({ type: "text", text: " " })
			else snippet.push(...between)
		}
		snippet.push(field)
		last = key
	}
	return snippet
}

function joinText(left, right) {
	const clock = field => field?.type === "time" && /^[hms]/i.test(field.pattern)
	return { type: "text", text: clock(left) && clock(right) ? ":" : " " }
}

// Inserts fields before `before`, or at the end of the line if it is null.
function insertFields(line, fields, before) {
	const index = before ? line.fields.indexOf(before) : line.fields.length
	const left = line.fields[index - 1]
	const right = line.fields[index]
	const inserted = fields.slice()
	if (left && !isSeparator(left) && !isSeparator(fields[0])) inserted.unshift(joinText(left, fields[0]))
	if (right && !isSeparator(right) && !isSeparator(fields[fields.length - 1])) inserted.push(joinText(fields[fields.length - 1], right))
	line.fields.splice(index, 0, ...inserted)
}

// Moves fields to `target`, which is one of
//   { line, index }  in a line, before the field at `index` or at its end
//   { newLine }      to a line of their own before the line at `newLine`
//   { at }           to a free place
// Returns { lines, keys }, with the fields' new keys.
export function moveFields(lines, keys, target, textSize) {
	const next = copyLines(lines)
	const sizes = fieldSizes(next, textSize)
	const moved = resolve(next, keys)
	const contents = moved.filter(field => !isSeparator(field))
	if (!moved.length) return { lines, keys }
	const done = result => {
		const kept = result.filter(line => line.fields.length)
		keepSizes(kept, sizes, textSize)
		return { lines: kept, keys: locate(kept, moved) }
	}

	const source = next.find(line => line.fields.includes(moved[0]))
	if (target.at && source.at && source.fields.every(field => moved.includes(field) || isSeparator(field))) {
		source.at = target.at
		return done(next)
	}

	const line = next[target.line]
	let before = null
	if (line) {
		before = line.fields.slice(target.index).find(field => !isSeparator(field) && !moved.includes(field)) ?? null
		if (contents.length === 1 && line === source && swapFields(line, contents[0], before)) return done(next)
	}

	const snippet = copyFields(next, keys).map(field => moved.includes(field) ? field : Object.assign({}, field))
	const anchor = target.newLine !== undefined ? next[target.newLine] : null
	for (const field of moved) takeField(next.find(line => line.fields.includes(field)), field)

	if (line && line.fields.length) insertFields(line, snippet, before)
	else if (line) line.fields = snippet
	else {
		const added = { fields: snippet, at: target.at ?? null }
		next.splice(anchor ? next.indexOf(anchor) : next.length, 0, added)
	}
	return done(next)
}

// Reorders fields around separators that stay in place, as in `dd/MM/yyyy`. Returns false if
// the separators passed over differ.
function swapFields(line, field, before) {
	const { fields } = line
	const slots = fields.map((field, index) => isSeparator(field) ? -1 : index).filter(index => index >= 0)
	const from = slots.indexOf(fields.indexOf(field))
	let to = before ? slots.indexOf(fields.indexOf(before)) : slots.length
	if (to > from) --to
	if (to === from) return true
	const first = slots[Math.min(from, to)]
	const last = slots[Math.max(from, to)]
	const passed = []
	for (let slot = Math.min(from, to); slot < Math.max(from, to); ++slot)
		passed.push(fields.slice(slots[slot] + 1, slots[slot + 1]).map(field => field.text).join(""))
	if (!passed[0] || passed.some(text => text !== passed[0]) || first === last) return false
	const contents = slots.map(index => fields[index])
	contents.splice(to, 0, contents.splice(from, 1)[0])
	slots.forEach((index, slot) => { fields[index] = contents[slot] })
	return true
}

// Adds a copied line of fields, in place after the field at `after` or else as a line of its own.
export function pasteFields(lines, fields, at, after, textSize) {
	const next = copyLines(lines)
	const sizes = fieldSizes(next, textSize)
	const pasted = fields.map(field => Object.assign({}, field))
	const line = after && next[after.line]
	if (line) insertFields(line, pasted, line.fields.slice(after.index + 1).find(field => !isSeparator(field)) ?? null)
	else next.push({ fields: pasted, at })
	keepSizes(next, sizes, textSize)
	return { lines: next, keys: locate(next, pasted.filter(field => !isSeparator(field))) }
}

// Replaces a line with what it was edited to, or adds one if there is none at `index`.
export function editLine(lines, index, parsed, textSize) {
	const next = copyLines(lines)
	const old = next[index]
	const rows = old?.at ? [[].concat(...parsed.map((fields, row) => row ? [{ type: "text", text: " " }, ...fields] : fields))] : parsed
	const edited = rows.map(fields => fields.some(field => !isSeparator(field) || field.text.trim()) ? fields : [])
	const added = edited.map(fields => ({
		fields: old ? keepStyles(old.fields, fields).map(field => Object.assign({}, field)) : fields,
		at: old?.at ?? null,
	}))
	if (old) {
		const size = defaultSize(old.fields, textSize)
		keepSizes(added, new Map([].concat(...added.map(line => line.fields)).map(field => [field, size])), textSize)
	}
	next.splice(index, old ? 1 : 0, ...added)
	return { lines: next, first: index, count: added.length }
}
