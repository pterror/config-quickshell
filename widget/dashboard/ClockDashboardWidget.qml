import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Io
import "../../library/ClockLayout.mjs" as ClockLayout
import qs.io
import qs.component
import qs

// A clock made of fields, such as hours or a word, that can be edited as the text of a pattern
// and dragged around. ClockLayout describes how they are saved. The parts of this widget are its
// fields, named "line:index".
DashboardWidget {
	id: root
	customizeText: true
	customizeAlignment: true
	partsMovable: true
	partsLayout: JSON.stringify(lines.map(line => line.fields.map(field =>
		[field.type, field.pattern, field.format, field.alias, field.text])))
	contentMargins: 4
	gripSpace: false
	implicitWidth: 188
	defaultTextSize: Math.max(...lines.map(line => ClockLayout.defaultSize(line.fields, themeSize)))
	preferredContentHeight: Math.max(72, minimumContentHeight)
	// Lines have some empty space of their own, which may take the place of the margins.
	minimumContentHeight: contentMargins + Math.max(column.height,
		...lineItems(freeLines).map(item => item.height))
	// A line with sizes of its own needs its width. Others shrink to fit.
	minimumContentWidth: Math.max(100, ...lineItems(columnLines).concat(lineItems(freeLines))
		.filter(item => item.sized).map(item => Math.ceil(item.naturalWidth) + contentMargins * 2))

	readonly property real themeSize: Config._.style.widget.fontSize
	readonly property var locale: typeof Config._.dateLocale === "string" ? Qt.locale(Config._.dateLocale)
		: Config._.dateLocale ?? Qt.locale()
	readonly property var systemFormats: ({
		shortTime: locale.timeFormat(Locale.ShortFormat), longTime: locale.timeFormat(Locale.LongFormat),
		shortDate: locale.dateFormat(Locale.ShortFormat), longDate: locale.dateFormat(Locale.LongFormat),
	})
	readonly property var lines: ClockLayout.readClockLines(settings, systemFormats)
	// The lines with the edit in progress.
	readonly property var shownLines: textEditing && editedText !== editedPattern.text ? editedLines().lines : lines

	// The line being edited as text, which is a new one if there is none at this index.
	property int editedLine: 0
	property string editedText: ""
	property var editedPattern: ({ text: "", known: [] })

	// What is being dragged where, as { keys, target, x, y, marker }, or null.
	property var _drag: null
	readonly property bool draggingParts: !!_drag

	readonly property string zoneLabel: timeZone ? timeZone.replace(/_/g, " ") : qsTr("Local time")
	readonly property string clockLabel: String(settings.label ?? "").trim()
	readonly property string timeZone: settings.timeZone ?? ""
	readonly property real zoneOffset: timeZone === "UTC" ? 0 : offsetMinutes
	readonly property var zonedTime: timeZone && Number.isFinite(zoneOffset)
		? new Date(Number(Time.time) + zoneOffset * Config._MIN_MS) : null
	readonly property int minute: Math.floor(Number(Time.time) / Config._MIN_MS)
	readonly property string zoneDirectory: Quickshell.env("TZDIR") || "/etc/zoneinfo"
	property real offsetMinutes: NaN
	property string remoteAbbreviation: ""

	function refreshOffset() {
		if (!timeZone || timeZone === "UTC" || lookup.running) return
		lookup.requestZone = timeZone
		lookup.requestMinute = minute
		lookup.running = true
	}

	onTimeZoneChanged: {
		offsetMinutes = NaN
		remoteAbbreviation = ""
		refreshOffset()
	}
	onMinuteChanged: refreshOffset()
	Component.onCompleted: refreshOffset()

	Process {
		id: lookup
		property string requestZone
		property int requestMinute
		command: ["sh", "-c", 'if [ ! -d "$TZDIR" ]; then export TZDIR=/usr/share/zoneinfo; fi; [ -f "$TZDIR/$1" ] && TZ=":$1" date -d "@$2" "+%z %Z"',
			"sh", requestZone, String(requestMinute * 60)]
		environment: ({ TZDIR: root.zoneDirectory })
		stdout: StdioCollector { id: offsetOutput }
		onExited: code => {
			if (requestZone !== root.timeZone || requestMinute !== root.minute) {
				Qt.callLater(root.refreshOffset)
				return
			}
			const match = code === 0 ? offsetOutput.text.trim().match(/^([+-])(\d\d)(\d\d)(?:\s+(\S+))?$/) : null
			root.offsetMinutes = match
				? (match[1] === "-" ? -1 : 1) * (Number(match[2]) * 60 + Number(match[3])) : NaN
			root.remoteAbbreviation = match?.[4] ?? ""
		}
	}

	function zoneText(field) {
		if (field.alias?.trim()) return field.alias
		if (field.format === "city") return zoneLabel.split("/").pop()
		if (field.format === "abbreviation") {
			if (timeZone === "UTC") return "UTC"
			return (timeZone ? remoteAbbreviation : Qt.formatDateTime(Time.time, "t")) || zoneLabel
		}
		if (field.format === "offset") {
			const minutes = timeZone ? zoneOffset : -Time.time.getTimezoneOffset()
			if (!Number.isFinite(minutes)) return "—"
			const absolute = Math.abs(minutes)
			const hours = String(Math.floor(absolute / 60)).padStart(2, "0")
			const remainder = String(absolute % 60).padStart(2, "0")
			return minutes === 0 ? "UTC" : "UTC" + (minutes < 0 ? "−" : "+") + hours + ":" + remainder
		}
		return zoneLabel
	}

	function fieldText(field: var, lineIndex: int): string {
		if (field.type === "zone") return zoneText(field)
		if (field.type === "label") return clockLabel
		if (field.type === "text") return field.text
		if (timeZone && !zonedTime) return "—"
		if (field.type === "date") {
			const day = zonedTime ? new Date(zonedTime.getUTCFullYear(), zonedTime.getUTCMonth(), zonedTime.getUTCDate(), 12) : Time.time
			return day.toLocaleString(locale, field.pattern)
		}
		const time = zonedTime ? new Date(2000, 0, 15, zonedTime.getUTCHours(), zonedTime.getUTCMinutes(), zonedTime.getUTCSeconds())
			: Time.time
		if (!/^h/.test(field.pattern)) return time.toLocaleString(locale, field.pattern)
		const hours = showsTwelveHours(lineIndex) ? time.getHours() % 12 || 12 : time.getHours()
		return String(hours).padStart(field.pattern.length, "0")
	}

	// As in Qt, `h` is a 12-hour clock if there is an AM or PM. That can be on another line, where
	// it may have been dragged from this one.
	function showsTwelveHours(lineIndex: int): bool {
		const has = (line, pattern) => line.fields.some(field => field.type === "time" && pattern.test(field.pattern))
		return has(shownLines[lineIndex], /^ap$/i)
			|| shownLines.some(line => has(line, /^ap$/i) && !has(line, /^h/i))
	}

	function lineItems(repeater: var): var {
		const items = []
		for (let index = 0; index < repeater.count; ++index) {
			const item = repeater.itemAt(index)
			if (item?.visible) items.push(item)
		}
		return items
	}

	function lineItem(index: int): var {
		const item = shownLines[index]?.at ? freeLines.itemAt(index) : columnLines.itemAt(index)
		return item?.visible ? item : null
	}

	function partKey(part: string): var {
		const [line, index] = part.split(":").map(Number)
		return { line, index }
	}

	function selectFields(keys: var) {
		if (editing) editor.parts = keys.filter(key => shownLines[key.line]?.fields[key.index]?.text?.trim() !== "")
			.map(key => key.line + ":" + key.index)
	}

	function partStyle(part: string): var {
		const key = partKey(part)
		return shownLines[key.line]?.fields[key.index] ?? ({})
	}

	function saveLines(next: var, preview = false) {
		saveSettings({ clockRows: ClockLayout.writeClockRows(next), displayTemplate: undefined }, preview)
	}

	function savePartStyles(names: var, change: var, preview: bool) {
		const saved = ClockLayout.readClockLines(_instance?.settings ?? {}, systemFormats)
		saveLines(saved.map((line, lineIndex) => ({
			at: line.at,
			fields: line.fields.map((field, index) => {
				if (!names.includes(lineIndex + ":" + index)) return field
				const next = Object.assign({}, field, change)
				for (const key of Object.keys(change)) if (next[key] === undefined) delete next[key]
				return next
			}),
		})), preview)
	}

	function editTextAt(point: point, add: bool): bool {
		const place = contentItem.mapFromItem(root, point)
		const contains = item => {
			const inner = item.mapFromItem(contentItem, place)
			return inner.y >= 0 && inner.y < item.height && inner.x >= 0 && inner.x < item.width
		}
		const item = lineItems(freeLines).reverse().find(contains) ?? lineItems(columnLines).find(contains)
		if (item) startTextEditing(item.index)
		else if (add) startTextEditing(lines.length)
		return !!item || add
	}

	function editPartText(part: string): bool {
		startTextEditing(partKey(part).line)
		return true
	}

	function startTextEditing(lineIndex: int) {
		finishTextEditing()
		const line = lines[lineIndex]
		editedPattern = line ? ClockLayout.linePattern(line.fields, field => field.type === "label" ? clockLabel : zoneText(field))
			: { text: "", known: [] }
		editedLine = lineIndex
		editedText = editedPattern.text
		textEditing = true
		input.text = editedText
		input.forceActiveFocus()
		input.cursorPosition = input.length
	}

	function editedLines(): var {
		return ClockLayout.editLine(lines, editedLine, ClockLayout.parsePattern(editedText, editedPattern.known), themeSize)
	}

	function finishTextEditing() {
		if (!textEditing) return
		const changed = editedText !== editedPattern.text
		const { lines: edited, first, count } = changed ? editedLines() : { lines, first: editedLine, count: lines[editedLine] ? 1 : 0 }
		const kept = edited.filter(line => line.fields.length)
		const fields = edited.slice(first, first + count).reduce((all, line) => all.concat(line.fields), [])
		textEditing = false
		if (changed && kept.length) saveLines(kept)
		if (input.activeFocus) forceActiveFocus()
		if (!kept.length) return
		const keys = []
		kept.forEach((line, lineIndex) => line.fields.forEach((field, index) => {
			if (fields.includes(field)) keys.push({ line: lineIndex, index })
		}))
		selectFields(keys)
	}

	function dragParts(from: point, to: point) {
		const keys = _drag?.keys ?? selectedParts.map(partKey)
		const isDragged = (line, index) => keys.some(key => key.line === line && key.index === index)
		const bounds = _drag?.bounds ?? fieldBounds(keys)
		if (!bounds) return
		const x = Math.max(-bounds.x, Math.min(to.x - from.x, contentItem.width - bounds.x - bounds.width))
		const y = Math.max(-bounds.y, Math.min(to.y - from.y, contentItem.height - bounds.y - bounds.height))
		const drag = { keys, bounds, x, y, marker: null, target: { at: {
			x: (bounds.x + x) / Math.max(1, contentItem.width - bounds.width),
			y: (bounds.y + y) / Math.max(1, contentItem.height - bounds.height),
		} } }

		const reach = 12
		const free = lineItems(freeLines).filter(item => !shownLines[item.index].fields.every((field, index) => isDragged(item.index, index)))
		const inColumn = lineItems(columnLines)
		for (const item of free.concat(inColumn)) {
			const rect = item.textRect(contentItem)
			if (to.x < rect.x - reach || to.x > rect.x + rect.width + reach) continue
			const edge = inColumn.includes(item) ? Math.min(rect.height / 4, 6) : 0
			const isFirst = item === inColumn[0]
			const isLast = item === inColumn[inColumn.length - 1]
			const top = rect.y
			const bottom = rect.y + rect.height
			if (edge && (to.y >= top - (isFirst ? reach : 0) && to.y < top + edge
				|| to.y > bottom - edge && to.y <= bottom + (isLast ? reach : 0))) {
				const after = to.y > (top + bottom) / 2
				drag.target = { newLine: after ? inColumn[inColumn.indexOf(item) + 1]?.index ?? lines.length : item.index }
				drag.marker = Qt.rect(rect.x, after ? bottom - 1 : top - 1, rect.width, 2)
				break
			}
			if (to.y < top || to.y > bottom) continue
			let index = 0
			let markerX = rect.x + rect.width
			for (; index < item.fields.count; ++index) {
				const part = item.fields.itemAt(index)
				const left = part.mapToItem(contentItem, 0, 0).x
				if (to.x < left + part.width * item.fit / 2) {
					markerX = left
					break
				}
			}
			drag.target = { line: item.index, index }
			drag.marker = Qt.rect(markerX - 1, top, 2, rect.height)
			break
		}
		_drag = drag
	}

	function dropParts(cancel: bool) {
		const drag = _drag
		_drag = null
		if (cancel || !drag) return
		const moved = ClockLayout.moveFields(lines, drag.keys, drag.target, themeSize)
		saveLines(moved.lines)
		selectFields(moved.keys)
	}

	// The rectangle around fields, in the content's coordinates.
	function fieldBounds(keys: var): var {
		const rects = keys.map(key => lineItem(key.line)?.fields.itemAt(key.index)).filter(Boolean)
			.map(item => item.mapToItem(contentItem, 0, 0, item.width, item.height))
		if (!rects.length) return null
		const left = Math.min(...rects.map(rect => rect.x))
		const top = Math.min(...rects.map(rect => rect.y))
		return Qt.rect(left, top, Math.max(...rects.map(rect => rect.x + rect.width)) - left,
			Math.max(...rects.map(rect => rect.y + rect.height)) - top)
	}

	// Moves free lines by pixels. A field in a line moves past its neighbor instead.
	function nudgeParts(x: real, y: real) {
		const keys = selectedParts.map(partKey)
		const places = lines.map((line, index) => line.at && keys.some(key => key.line === index) ? lineItem(index) : null)
		if (places.some(Boolean)) {
			const shifted = (value, change, room) => Math.max(0, Math.min(1, value + change / savedScale / Math.max(1, room)))
			saveLines(lines.map((line, index) => places[index] ? { fields: line.fields, at: {
				x: shifted(line.at.x, x, contentItem.width - places[index].width),
				y: shifted(line.at.y, y, contentItem.height - places[index].height),
			} } : line))
			return
		}
		if (keys.length !== 1 || !x) return
		const [{ line, index }] = keys
		const content = lines[line].fields.map((field, index) => ClockLayout.isSeparator(field) ? -1 : index).filter(index => index >= 0)
		const place = content.indexOf(index) + (x < 0 ? -1 : 2)
		if (place < 0 || place > content.length) return
		const moved = ClockLayout.moveFields(lines, keys, { line, index: content[place] ?? lines[line].fields.length }, themeSize)
		saveLines(moved.lines)
		selectFields(moved.keys)
	}

	function removeParts() {
		const removed = ClockLayout.removeFields(lines, selectedParts.map(partKey), themeSize)
		// A clock without fields would show the default ones.
		if (!removed) return
		saveLines(removed.lines)
		selectFields([])
	}

	function copyParts(): var {
		const keys = selectedParts.map(partKey)
		const fields = ClockLayout.copyFields(lines, keys)
		const at = lines[keys[0]?.line]?.at
		return at && fields.length ? ClockLayout.writeClockRows([{ fields, at }])[0] : fields
	}

	function pasteParts(fields: var) {
		const [copied] = ClockLayout.readClockLines({ clockRows: [fields] }, systemFormats)
		const at = copied.at ? { x: Math.min(1, copied.at.x + 0.08), y: Math.min(1, copied.at.y + 0.08) } : null
		const last = selectedParts.map(partKey).sort((a, b) => a.line - b.line || a.index - b.index).pop()
		const pasted = ClockLayout.pasteFields(lines, copied.fields, at, at ? null : last, themeSize)
		saveLines(pasted.lines)
		selectFields(pasted.keys)
	}

	settingsComponent: Component { ClockEditor { zoneDirectory: root.zoneDirectory } }

	headerAction: Component {
		HoverIcon {
			source: Config.iconUrl("flat/add.svg")
			maxSize: 14
			toolTip: qsTr("Add a line")
			Accessible.name: toolTip
			onClicked: {
				root.editor.startEditing(root)
				root.startTextEditing(root.lines.length)
			}
		}
	}

	component ClockLine: Item {
		id: line
		required property int index
		property bool free: false
		readonly property var modelLine: root.shownLines[index]
		readonly property alias fields: fieldItems
		readonly property bool sized: modelLine?.fields.some(field => field.size !== undefined)
			|| root.settings.textSize !== undefined
		readonly property real fallbackSize: ClockLayout.defaultSize(modelLine?.fields ?? [], root.themeSize)
		readonly property real naturalWidth: measure(item => item.reservedWidth, (sum, width) => sum + width)
		readonly property real ascent: measure(item => item.baselineOffset, Math.max)
		readonly property real naturalHeight: measure(item => ascent - item.baselineOffset + item.implicitHeight, Math.max)
		// Scales the line down if it is too wide.
		readonly property real fit: Math.min(1, root.contentItem.width / Math.max(1, naturalWidth))
		// The room for the text field above the line while it is being edited.
		readonly property real editorSpace: root.textEditing && root.editedLine === index ? input.height : 0

		visible: !!modelLine && !!modelLine.at === free
		implicitWidth: naturalWidth * fit
		implicitHeight: naturalHeight * fit

		function measure(size, combine) {
			let result = 0
			for (let index = 0; index < fieldItems.count; ++index) {
				const item = fieldItems.itemAt(index)
				if (item) result = combine(result, size(item))
			}
			return result
		}

		function textRect(target) {
			return row.mapToItem(target, 0, 0, row.width, row.height)
		}

		Row {
			id: row
			y: line.editorSpace
			x: line.free || root.settings.alignment === "left" ? 0
				: root.settings.alignment === "right" ? line.width - width * line.fit : (line.width - width * line.fit) / 2
			height: line.naturalHeight
			scale: line.fit
			transformOrigin: Item.TopLeft

			Repeater {
				id: fieldItems
				model: line.visible ? line.modelLine.fields.length : 0

				WidgetText {
					id: fieldItem
					required property int index
					readonly property var field: line.modelLine?.fields[index] ?? { type: "text", text: "" }
					readonly property bool dragged: root._drag?.keys.some(key => key.line === line.index && key.index === index) ?? false
					// The same while the digits change.
					readonly property real reservedWidth: Math.max(metrics.advanceWidth, implicitWidth)

					widget: root
					widgetPart: field.type === "text" && !field.text.trim() ? "" : line.index + ":" + index
					defaultSize: root.configuredTextSize(line.fallbackSize)
					defaultColor: Config._.style.panel.fg
					textFormat: Text.PlainText
					text: root.fieldText(field, line.index)
					opacity: dragged ? 0.8 : 1
					transform: Translate {
						x: fieldItem.dragged ? root._drag.x / line.fit : 0
						y: line.ascent - fieldItem.baselineOffset + (fieldItem.dragged ? root._drag.y / line.fit : 0)
					}

					TextMetrics {
						id: metrics
						font: fieldItem.font
						text: fieldItem.text.replace(/\d/g, "0")
					}
				}
			}
		}
	}

	Column {
		id: column
		anchors.verticalCenter: parent.verticalCenter
		width: parent.width

		Repeater {
			id: columnLines
			model: root.shownLines.length

			ClockLine {
				width: column.width
				height: implicitHeight + editorSpace
			}
		}

		// The text field for a new line, or for one with nothing in it yet.
		Item {
			visible: root.textEditing && !root.lineItem(root.editedLine)
			width: column.width
			height: input.height
		}
	}

	Repeater {
		id: freeLines
		model: root.shownLines.length

		ClockLine {
			free: true
			z: 1
			width: implicitWidth
			height: implicitHeight
			x: (modelLine?.at?.x ?? 0) * (root.contentItem.width - width)
			y: (modelLine?.at?.y ?? 0) * (root.contentItem.height - height)
		}
	}

	Rectangle {
		visible: !!root._drag?.marker
		x: root._drag?.marker?.x ?? 0
		y: root._drag?.marker?.y ?? 0
		z: 2
		width: root._drag?.marker?.width ?? 0
		height: root._drag?.marker?.height ?? 0
		color: Config._.style.selection.outline
	}

	QQC.TextArea {
		id: input
		readonly property var line: root.textEditing ? root.lineItem(root.editedLine) : null
		readonly property bool aboveFreeLine: line?.free ?? false
		visible: root.textEditing
		z: 3
		width: aboveFreeLine ? Math.min(root.contentItem.width, Math.max(120, line.width)) : root.contentItem.width
		x: aboveFreeLine ? Math.min(line.x, root.contentItem.width - width) : 0
		y: aboveFreeLine ? (line.y >= height ? line.y - height : line.y + line.height)
			: column.y + (line ? line.y : column.height - height)
		placeholderText: qsTr("hh:mm, ddd d MMM, or words")
		Accessible.name: qsTr("Clock line")
		selectByMouse: true
		textFormat: TextEdit.PlainText
		wrapMode: TextEdit.Wrap
		padding: Config._.style.button.margins
		color: Config._.style.widget.fg
		placeholderTextColor: Config._.style.secondaryFg
		font.family: Config._.font.family
		font.pointSize: Config._.style.widget.fontSize
		selectionColor: Config._.style.textSelection.bg
		selectedTextColor: Config._.style.widget.fg
		background: PanelSurface { radius: theme.widget.radius }

		onTextChanged: if (root.textEditing) root.editedText = text
		onActiveFocusChanged: if (!activeFocus) root.finishTextEditing()

		Keys.onPressed: event => {
			const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
			if (event.key !== Qt.Key_Escape && (!enter || event.modifiers & Qt.ShiftModifier)) return
			event.accepted = true
			root.finishTextEditing()
		}
	}
}
