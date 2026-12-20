import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Io
import "../../library/ClockLayout.mjs" as ClockLayout
import qs.io
import qs.component
import qs

DashboardWidget {
	id: root
	contentMargins: 4
	implicitWidth: 188
	preferredContentHeight: Math.max(72, face.implicitHeight + contentMargins * 2)
	minimumContentHeight: face.implicitHeight + contentMargins * 2

	property int selectedLine: -1
	property int selectedPart: -1
	property int draggedLine: -1
	property int dropLine: -1
	property int dropPart: -1
	property bool dropAsNewLine: false
	property string editorMode: "clock"
	property bool editorVisible: false
	property int textEditLine: -2
	property int textEditPart: -1
	property Item textEditAnchor: null
	readonly property bool editingTextOnClock: textEditLine >= -1
	readonly property real textEditorHeight: Math.max(46,
		(textEditor.item?.contentHeight ?? 0) + 2 * Config._.style.button.margins)
	readonly property var lines: ClockLayout.readClockRows(settings)
	readonly property var selectedField: lines[selectedLine]?.[selectedPart] ?? null
	readonly property int fieldCount: lines.reduce((count, line) => count + line.length, 0)

	readonly property string zoneLabel: timeZone ? timeZone.replace(/_/g, " ") : qsTr("Local time")
	readonly property string clockLabel: (settings.label ?? "").trim()
	readonly property int textAlignment: settings.alignment === "left" ? Text.AlignLeft
		: settings.alignment === "right" ? Text.AlignRight : Text.AlignHCenter
	readonly property string timeZone: settings.timeZone ?? ""
	readonly property string dateFormat: settings.dateFormat ?? "off"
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

	function clockText(pattern = "", format = "") {
		let time = Time.time
		if (timeZone) {
			if (!zonedTime) return "—"
			time = new Date(2000, 0, 15, zonedTime.getUTCHours(), zonedTime.getUTCMinutes(), zonedTime.getUTCSeconds())
		}
		if (pattern) return Qt.formatTime(time, pattern)
		if (format === "system") return Config.formatTime(time, Locale.ShortFormat)
		if (settings.format === "custom") return Qt.formatTime(time, settings.timePattern?.trim() || "HH:mm:ss")
		const seconds = settings.showSeconds === true
		if (settings.format === "12h") return Qt.formatTime(time, seconds ? "h:mm:ss AP" : "h:mm AP")
		if (settings.format === "24h") return Qt.formatTime(time, seconds ? "HH:mm:ss" : "HH:mm")
		return Config.formatTime(time, seconds ? Locale.LongFormat : Locale.ShortFormat)
	}

	function dateText(pattern = "", format = "") {
		let day = Time.time
		if (timeZone) {
			if (!zonedTime) return "—"
			day = new Date(zonedTime.getUTCFullYear(), zonedTime.getUTCMonth(), zonedTime.getUTCDate(), 12)
		}
		if (pattern) return Qt.formatDate(day, pattern)
		if (format) return Config.formatDate(day, format === "long" ? Locale.LongFormat : Locale.ShortFormat)
		if (dateFormat === "custom") return Qt.formatDate(day, settings.datePattern?.trim() || "ddd, d MMM")
		if (dateFormat === "iso") return Qt.formatDate(day, "yyyy-MM-dd")
		return Config.formatDate(day, dateFormat === "long" ? Locale.LongFormat : Locale.ShortFormat)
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

	function fieldText(field) {
		switch (field.type) {
		case "time": return clockText(field.pattern, field.format)
		case "date": return dateText(field.pattern, field.format)
		case "zone": return zoneText(field)
		case "label": return clockLabel
		default: return field.text ?? ""
		}
	}

	function writeLines(next) {
		if (JSON.stringify(next) === JSON.stringify(lines)) return
		const values = Object.assign({}, settings, { clockRows: next })
		delete values.displayTemplate
		Config.updateWidgetInstance(instanceId, { settings: values })
	}

	function startTextEditing(lineIndex, partIndex, anchorItem = null, focus = true) {
		textEditPart = partIndex
		textEditAnchor = anchorItem
		textEditLine = lineIndex
		if (focus) focusTextEditor()
	}

	function focusTextEditor() {
		const editor = textEditor.item
		if (!editor) return
		editor.forceActiveFocus()
		editor.cursorPosition = editor.length
	}

	function finishTextEditing(text, save) {
		if (!editingTextOnClock) return
		const line = textEditLine
		const part = textEditPart
		textEditLine = -2
		textEditPart = -1
		textEditAnchor = null
		if (!save) return
		if (line < 0) {
			if (text.trim()) writeLines(lines.concat([[{ type: "text", text }]]))
			return
		}

		const field = lines[line]?.[part]
		if (!field || text === fieldText(field)) return
		const next = lines.map(row => row.slice())
		next[line][part] = { type: "text", text }
		writeLines(next)
	}

	function openFieldOptions(anchor, lineIndex, partIndex) {
		editorMode = lineIndex < 0 ? "add" : "field"
		selectedLine = lineIndex
		selectedPart = partIndex
		settingsRequested(anchor)
	}

	function addField(field) {
		const next = lines.concat([[field]])
		selectedLine = next.length - 1
		selectedPart = 0
		editorMode = "field"
		writeLines(next)
	}

	function updateField(patch) {
		if (!selectedField) return
		const next = lines.map(row => row.slice())
		next[selectedLine][selectedPart] = Object.assign({}, selectedField, patch)
		writeLines(next)
	}

	function moveField(fromLine, fromPart, toLine, toPart, newLine) {
		const selected = selectedField
		const next = ClockLayout.moveClockField(lines, fromLine, fromPart, toLine, toPart, newLine)
		if (selected) {
			const line = next.findIndex(row => row.includes(selected))
			selectedLine = line
			selectedPart = next[line]?.indexOf(selected) ?? -1
		}
		writeLines(next)
	}

	function previewDrop(point) {
		let index = 0
		while (index + 1 < rows.count && point.y >= rows.itemAt(index).y + rows.itemAt(index).height) ++index
		const row = rows.itemAt(index)
		const margin = Math.min(row.height / 4, 5)
		dropAsNewLine = point.y < row.y + margin || point.y > row.y + row.height - margin
		dropLine = dropAsNewLine && point.y > row.y + row.height / 2 ? index + 1 : index
		dropPart = 0
		if (dropAsNewLine) return
		while (dropPart < row.fields.count) {
			const field = row.fields.itemAt(dropPart)
			if (point.x < field.mapToItem(face, field.width / 2, 0).x) break
			++dropPart
		}
	}

	settingsComponent: Component {
		ClockEditor {
			zoneDirectory: root.zoneDirectory
			mode: root.editorMode
			field: root.selectedField
			fieldText: field ? root.fieldText(field) : ""
			canRemove: root.fieldCount > 1
			Component.onCompleted: root.editorVisible = true
			Component.onDestruction: if (root) root.editorVisible = false
			onFieldAdded: field => root.addField(field)
			onFieldUpdated: patch => root.updateField(patch)
			onTextRequested: isNew => {
				const line = isNew ? -1 : root.selectedLine
				const part = isNew ? -1 : root.selectedPart
				root.startTextEditing(line, part, rows.itemAt(line)?.fields.itemAt(part) ?? null, false)
			}
			onDismissed: if (root.editingTextOnClock) Qt.callLater(root.focusTextEditor)
			onFieldRemoved: {
				const next = ClockLayout.removeClockField(root.lines, root.selectedLine, root.selectedPart)
				root.selectedLine = -1
				root.selectedPart = -1
				root.editorMode = "add"
				root.writeLines(next)
			}
		}
	}

	onSettingsButtonClicked: {
		editorMode = "clock"
		selectedLine = -1
		selectedPart = -1
	}

	headerAction: Component {
		HoverIcon {
			id: addField
			source: Config.iconUrl("flat/add.svg")
			maxSize: 14
			toolTip: qsTr("Add clock field")
			Accessible.name: toolTip
			onClicked: root.openFieldOptions(addField, -1, -1)
		}
	}

	MouseArea {
		anchors.fill: parent
		enabled: !root.editingTextOnClock && !root.editorVisible
		cursorShape: Qt.IBeamCursor
		onDoubleClicked: root.startTextEditing(-1, -1)
	}

	Loader {
		id: textEditor
		parent: root.textEditAnchor ?? newTextSlot
		anchors.fill: parent
		active: root.editingTextOnClock
		z: 4

		sourceComponent: QQC.TextArea {
			id: input
			readonly property var original: root.lines[root.textEditLine]?.[root.textEditPart]
			property bool hasFocusOnce: false
			text: original ? root.fieldText(original) : ""
			placeholderText: qsTr("Type on the clock")
			Accessible.name: qsTr("Clock text")
			selectByMouse: true
			textFormat: TextEdit.PlainText
			wrapMode: TextEdit.Wrap
			padding: Config._.style.button.margins
			color: Config._.style.widget.fg
			font.family: Config._.font.family
			font.pointSize: Config._.style.widget.fontSize
			selectionColor: Config._.style.textSelection.bg
			selectedTextColor: Config._.style.widget.fg

			background: Rectangle {
				radius: Config._.style.widget.radius
				color: Config._.style.primaryBg
				border.color: Config._.style.glass.borderHover
				border.width: Config._.style.widget.border
			}

			onActiveFocusChanged: {
				if (activeFocus) hasFocusOnce = true
				else if (hasFocusOnce && root?.editingTextOnClock) root.finishTextEditing(text, true)
			}

			Keys.onPressed: event => {
				if (event.key === Qt.Key_Escape) {
					event.accepted = true
					root.finishTextEditing(text, false)
				} else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
					event.accepted = true
					if (event.modifiers & Qt.ShiftModifier) {
						const position = selectionStart
						remove(selectionStart, selectionEnd)
						insert(position, "\n")
						cursorPosition = position + 1
					} else root.finishTextEditing(text, true)
				}
			}
		}
	}

	ColumnLayout {
		id: face
		anchors.centerIn: parent
		width: parent.width
		spacing: 0

		Repeater {
			id: rows
			model: root.lines

			Item {
				id: line
				required property int index
				required property var modelData
				readonly property int rowSize: modelData.length === 1
					? (modelData[0].type === "time" ? 22 : Config._.style.widget.fontSize) : 16
				readonly property var fieldValues: modelData.map(item => root.fieldText(item))
				readonly property int textLines: fieldValues.reduce((count, value) =>
					Math.max(count, value.split("\n").length), 1)
				readonly property real textScale: rowMetrics.advanceWidth > width && width > 0
					? width / rowMetrics.advanceWidth : 1
				property alias fields: parts

				Layout.fillWidth: true
				implicitHeight: Math.max(root.textEditLine === index ? root.textEditorHeight : 0,
					lineMetrics.height + (textLines - 1) * lineMetrics.lineSpacing)
				z: root.draggedLine === index ? 2 : 0

				TextMetrics {
					id: rowMetrics
					font.family: Config._.font.family
					font.pointSize: line.rowSize
					text: line.fieldValues.map(value => value.split("\n").reduce((longest, part) =>
						part.length > longest.length ? part : longest, "")).join("")
				}

				FontMetrics {
					id: lineMetrics
					font: rowMetrics.font
				}

				Row {
					id: display
					x: root.textAlignment === Text.AlignLeft ? 0 : root.textAlignment === Text.AlignRight
						? parent.width - width : (parent.width - width) / 2
					height: parent.height

					Repeater {
						id: parts
						model: line.modelData

						Item {
							id: field
							required property int index
							required property var modelData

							readonly property bool textEditable: modelData.type === "text" || modelData.type === "label"
							readonly property bool textEditing: root.textEditAnchor === field
							width: Math.max(4, value.implicitWidth, textEditing
								? Math.min(140, value.implicitWidth + Math.max(0, line.width - rowMetrics.advanceWidth * line.textScale)) : 0)
							height: line.height
							z: fieldDrag.active ? 1 : 0
							activeFocusOnTab: true
							Accessible.role: Accessible.Button
							Accessible.name: value.text.trim() || qsTr("Clock text")
							readonly property bool selected: root.editorMode === "field"
								&& root.editorVisible && root.selectedLine === line.index && root.selectedPart === index

							function edit(contextual = false) {
								if (textEditable && !contextual && !root.editorVisible)
									root.startTextEditing(line.index, field.index, field)
								else root.openFieldOptions(field, line.index, field.index)
							}

							transform: Translate {
								x: fieldDrag.active ? fieldDrag.activeTranslation.x : 0
								y: fieldDrag.active ? fieldDrag.activeTranslation.y : 0
							}

							Rectangle {
								anchors.fill: parent
								radius: Config._.style.widget.radius
								color: field.selected || mouse.containsMouse || fieldDrag.active
									? Config._.style.widget.hoverBg : "transparent"
								border.color: Config._.style.widget.outline
								border.width: Config._.style.widget.border
								opacity: root.controlsVisible || root.editorVisible ? 1 : 0

								Behavior on opacity {
									enabled: !Config._.reducedMotion
									NumberAnimation { duration: Config._.style.button.animationDuration }
								}
							}

							Text {
								id: value
								anchors.centerIn: parent
								color: Config._.style.panel.fg
								font.family: Config._.font.family
								font.pointSize: Math.max(5, line.rowSize * line.textScale)
								textFormat: Text.PlainText
								text: root.fieldText(field.modelData)
							}

							MouseArea {
								id: mouse
								anchors.fill: parent
								hoverEnabled: true
								enabled: !field.textEditing
								acceptedButtons: Qt.LeftButton | Qt.RightButton
								cursorShape: fieldDrag.active ? Qt.ClosedHandCursor : field.textEditable ? Qt.IBeamCursor : Qt.OpenHandCursor
								onClicked: event => field.edit(event.button === Qt.RightButton)
							}

							Keys.onPressed: event => {
								if ([Qt.Key_F2, Qt.Key_Return, Qt.Key_Space].includes(event.key)) {
									field.edit()
									event.accepted = true
								}
							}

							DragHandler {
								id: fieldDrag
								target: null
								enabled: !root.editingTextOnClock
								onActiveTranslationChanged: if (active) root.previewDrop(face.mapFromItem(null, centroid.scenePosition))
								onActiveChanged: {
									if (active) {
										root.draggedLine = line.index
										root.dropLine = -1
									} else if (root.draggedLine === line.index) {
										const targetLine = root.dropLine
										const targetPart = root.dropPart
										const asNewLine = root.dropAsNewLine
										root.draggedLine = -1
										root.dropLine = -1
										root.moveField(line.index, field.index, targetLine, targetPart, asNewLine)
									}
								}
							}
						}
					}
				}

				Rectangle {
					visible: root.draggedLine >= 0 && !root.dropAsNewLine && root.dropLine === line.index
					x: display.x + (parts.itemAt(root.dropPart)?.x ?? display.width)
					width: 2
					height: parent.height
					color: Config._.style.panel.accent
					z: 3
				}

			}
		}

		Item {
			id: newTextSlot
			visible: root.textEditLine === -1
			Layout.fillWidth: true
			Layout.preferredHeight: root.textEditorHeight
		}

		Rectangle {
			parent: face.parent
			visible: root.draggedLine >= 0 && root.dropAsNewLine
			x: face.x
			y: face.y + (root.dropLine < rows.count ? rows.itemAt(root.dropLine)?.y ?? 0 : face.height)
			width: face.width
			height: 1
			color: Config._.style.panel.accent
			z: 3
		}
	}
}
