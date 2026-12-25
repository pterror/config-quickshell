import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import "../library/WidgetClipboard.mjs" as Clipboard
import qs
import qs.component
import qs.component as UI

// Selects, moves and edits the widgets on one screen, and holds what opens over them for that.
//
// A press selects a widget, which only gives it the keyboard. Editing starts with a double click
// and leads from the widget to its parts and their text, and Escape leads back out.
Item {
	id: root

	// Finds the widget item with an instance ID.
	required property var findWidget
	// What key presses go to while no widget is selected.
	required property Item idleFocus
	readonly property bool menuOpen: menu.visible || !!widgetMenu
	// What a menu that a widget opened itself covers, if one is open.
	property Item widgetMenu: null

	property var selectedIds: []
	property string editingId: ""
	property var parts: []
	// How far the selected widgets are being dragged, as a point, or null.
	property var moveOffset: null
	property var _moveBounds: null
	property bool _nudged: false
	// The bars at the top and bottom of the screen can cover this.
	readonly property real _barSpace: Config._.style.hBar.height + Config._.style.panel.margins

	readonly property var editedWidget: editingId ? findWidget(editingId) : null
	readonly property bool toolbarShown: toolbar.visible
	readonly property var regions: [toolbar.visible ? toolbar : null, menu.visible ? menu.background : null, widgetMenu]

	// Nothing is selected anymore because the user asked to leave.
	signal exited()

	function press(widget: var, modifiers: int) {
		menu.close()
		const id = widget.instanceId
		if (editingId !== id) {
			if (editingId) stopEditing()
			if (modifiers & Qt.ShiftModifier)
				selectedIds = selectedIds.includes(id) ? selectedIds.filter(other => other !== id) : selectedIds.concat([id])
			else if (!selectedIds.includes(id)) selectedIds = [id]
		}
		// A text input takes the focus after this.
		Qt.callLater(focusSelected)
	}

	function focusSelected() {
		const widget = findWidget(selectedIds[selectedIds.length - 1] ?? "")
		const focused = root.Window.activeFocusItem
		if (widget && !_contains(widget, focused)) widget.forceActiveFocus()
		else if (!widget) idleFocus.forceActiveFocus()
	}

	function _contains(item: var, inner: var): bool {
		for (; inner; inner = inner.parent) if (inner === item) return true
		return false
	}

	function pressPart(widget: var, part: string, modifiers: int) {
		widget.finishTextEditing()
		if (modifiers & Qt.ShiftModifier) {
			if (part) parts = parts.includes(part) ? parts.filter(other => other !== part) : parts.concat([part])
		} else if (!part) parts = []
		else if (!parts.includes(part)) parts = [part]
		widget.forceActiveFocus()
	}

	// A press on one of several selected things may start a drag of all of them, so it only
	// becomes the only one selected on release.
	function click(widget: var, part: string, modifiers: int) {
		if (modifiers & Qt.ShiftModifier) return
		if (editingId === widget.instanceId && part) parts = [part]
		else if (selectedIds.length > 1) selectedIds = [widget.instanceId]
	}

	function doubleClick(widget: var, point: point) {
		const wasEditing = widget.editing
		if (!wasEditing) startEditing(widget)
		const part = widget.partAt(point)
		if (widget.editTextAt(point, wasEditing)) parts = []
		else parts = part ? [part] : []
	}

	function startEditing(widget: var) {
		menu.close()
		if (editingId !== widget.instanceId) stopEditing()
		selectedIds = [widget.instanceId]
		editingId = widget.instanceId
		parts = []
		widget.forceActiveFocus()
	}

	// Leaves the widget selected.
	function stopEditing() {
		const widget = editedWidget
		if (widget) {
			widget.finishTextEditing()
			if (Object.keys(widget.settingsPreview).length) widget.saveSettings(widget.settingsPreview)
		}
		editingId = ""
		parts = []
		if (widget && _contains(toolbar, root.Window.activeFocusItem)) widget.forceActiveFocus()
	}

	function clear() {
		menu.close()
		cancelMove()
		stopEditing()
		selectedIds = []
	}

	function _leave() {
		clear()
		idleFocus.forceActiveFocus()
		exited()
	}

	// Drops what no longer exists, such as after an undo.
	function prune() {
		if (editingId && !Config.widgetInstance(editingId)) {
			editingId = ""
			parts = []
		}
		const ids = selectedIds.filter(id => Config.widgetInstance(id))
		if (ids.length !== selectedIds.length) {
			selectedIds = ids
			Qt.callLater(focusSelected)
		}
		Qt.callLater(_pruneParts)
	}

	function _pruneParts() {
		if (!parts.length) return
		const existing = editedWidget?.partItems().map(item => item.widgetPart) ?? []
		if (parts.some(part => !existing.includes(part))) parts = parts.filter(part => existing.includes(part))
	}

	Connections {
		target: Config._.widgets
		function onInstancesChanged() { root.prune() }
	}

	function moveBy(widget: var, x: real, y: real) {
		// Shift may have just deselected it.
		if (!selectedIds.includes(widget.instanceId)) return
		if (!moveOffset) {
			const widgets = selectedIds.map(findWidget).filter(Boolean)
			_moveBounds = {
				left: Math.min(...widgets.map(item => item.x)), top: Math.min(...widgets.map(item => item.y)),
				right: Math.max(...widgets.map(item => item.x + item.width)),
				bottom: Math.max(...widgets.map(item => item.y + item.height)),
			}
		}
		moveOffset = Qt.point(
			Math.max(-_moveBounds.left, Math.min(x, width - _moveBounds.right)),
			Math.max(-_moveBounds.top, Math.min(y, height - _moveBounds.bottom)))
	}

	function finishMove() {
		if (!moveOffset) return
		if (moveOffset.x || moveOffset.y) _savePlaces()
		moveOffset = null
	}

	function _savePlaces() {
		const patches = {}
		for (const widget of selectedIds.map(findWidget).filter(Boolean))
			patches[widget.instanceId] = { x: widget.x, y: widget.y }
		Config.updateWidgetInstances(patches)
	}

	function cancelMove() {
		moveOffset = null
	}

	function _nudge(x: real, y: real, repeated: bool) {
		_nudged = Config.widgetHistory.group(() => {
			if (editedWidget && parts.length) {
				editedWidget.nudgeParts?.(x, y)
				return
			}
			moveBy(findWidget(selectedIds[0]), x, y)
			finishMove()
		}, repeated && _nudged)
	}

	function removeWidgets(ids: var) {
		if (ids.includes(editingId)) stopEditing()
		selectedIds = selectedIds.filter(id => !ids.includes(id))
		Config.removeWidgetInstances(ids)
		Qt.callLater(focusSelected)
	}

	function _selectedInstances(): var {
		return Config._widgetInstancesArray().filter(instance => selectedIds.includes(instance.id)
			&& !Config.widgetDefinition(instance.type)?.internal).map(instance => {
			const { x, y } = findWidget(instance.id) ?? instance
			return Object.assign({}, instance, { x, y })
		})
	}

	function copy(): bool {
		if (editedWidget && parts.length) {
			const fields = editedWidget.copyParts?.()
			if (!fields?.length) return false
			Quickshell.clipboardText = Clipboard.encodeFields(fields)
			return true
		}
		const widgets = _selectedInstances()
		if (!widgets.length) return false
		Quickshell.clipboardText = Clipboard.encodeWidgets(widgets)
		return true
	}

	function remove() {
		// The other widgets' parts can't be removed. Their widget stays too, since it isn't selected
		// as a whole.
		if (editedWidget && parts.length) editedWidget.removeParts?.()
		else removeWidgets(selectedIds)
	}

	function paste() {
		const content = Clipboard.decode(Quickshell.clipboardText, type => {
			const definition = Config.widgetDefinition(type)
			return !!definition?.component && !definition.internal
		})
		if (content?.widgets) _addCopies(content.widgets)
		else if (content?.fields) editedWidget?.pasteParts?.(content.fields)
	}

	function duplicate() {
		if (editedWidget && parts.length) {
			const fields = editedWidget.copyParts?.()
			if (fields?.length) editedWidget.pasteParts(fields)
		} else _addCopies(_selectedInstances())
	}

	// Places the copies a little off anything that is already in the same place.
	function _addCopies(copies: var) {
		if (!copies.length) return
		const taken = Config._widgetInstancesArray().map(instance => findWidget(instance.id) ?? instance)
		const step = 24
		let shift = 0
		while (shift < 20 * step && copies.some(copy => taken.some(other =>
			Math.abs(other.x - (copy.x ?? 0) - shift) < 2 && Math.abs(other.y - (copy.y ?? 0) - shift) < 2))) shift += step
		stopEditing()
		selectedIds = Config.addWidgetInstances(copies.map(copy => {
			const next = Object.assign({}, copy)
			// It may come from a larger screen.
			if (copy.width) next.width = Math.min(copy.width, width)
			if (copy.height) next.height = Math.min(copy.height, height)
			next.x = Math.max(0, Math.min((copy.x ?? 0) + shift, width - (next.width ?? 100)))
			next.y = Math.max(0, Math.min((copy.y ?? 0) + shift, height - (next.height ?? 100)))
			return next
		}))
		// The new widgets don't exist until the overlay has seen the change.
		Qt.callLater(() => Qt.callLater(focusSelected))
	}

	function undo() {
		_replay(() => Config.widgetHistory.undo())
	}

	function redo() {
		_replay(() => Config.widgetHistory.redo())
	}

	// Movable parts are named by their place, where another one may be afterwards.
	function _replay(change: var) {
		const layout = editedWidget?.partsLayout
		change()
		if (editedWidget?.partsMovable && editedWidget.partsLayout !== layout) parts = []
	}

	// Returns whether it used the key. Escape is only used while something is selected.
	function handleKey(event: var): bool {
		const focused = root.Window.activeFocusItem
		const typing = focused?.cursorPosition !== undefined
		const inWidget = selectedIds.some(id => _contains(findWidget(id), focused))
		if (event.key === Qt.Key_Escape) return _escape(typing && (inWidget || _contains(toolbar, focused)))
		if (typing) return false

		const command = event.modifiers & Qt.ControlModifier
		const shift = event.modifiers & Qt.ShiftModifier
		if (command) {
			switch (event.key) {
			case Qt.Key_Z:
				if (shift) redo()
				else undo()
				return true
			case Qt.Key_Y:
				redo()
				return true
			case Qt.Key_V:
				paste()
				return true
			}
		}
		if (!selectedIds.length) return false
		if (command) {
			switch (event.key) {
			case Qt.Key_C:
				copy()
				return true
			case Qt.Key_X:
				if (copy()) remove()
				return true
			case Qt.Key_D:
				duplicate()
				return true
			case Qt.Key_A:
				if (editedWidget) parts = [...new Set(editedWidget.partItems().map(item => item.widgetPart))]
				return !!editedWidget
			}
			return false
		}
		if (!editingId && selectedIds.length === 1 && findWidget(selectedIds[0])?.handleKey(event)) return true
		const step = shift ? 10 : 1
		switch (event.key) {
		case Qt.Key_Delete:
			remove()
			return true
		case Qt.Key_Left:
			_nudge(-step, 0, event.isAutoRepeat)
			return true
		case Qt.Key_Right:
			_nudge(step, 0, event.isAutoRepeat)
			return true
		case Qt.Key_Up:
			_nudge(0, -step, event.isAutoRepeat)
			return true
		case Qt.Key_Down:
			_nudge(0, step, event.isAutoRepeat)
			return true
		case Qt.Key_Tab:
		case Qt.Key_Backtab:
			if (!editedWidget) return false
			_selectNextPart(event.key === Qt.Key_Tab ? 1 : -1)
			return true
		case Qt.Key_Return:
		case Qt.Key_Enter:
		case Qt.Key_F2: {
			// A focused button in the widget uses these itself.
			const widget = findWidget(selectedIds[0])
			if (selectedIds.length !== 1 || !widget || focused !== widget) return false
			if (!editingId) startEditing(widget)
			else if (parts.length && widget.editPartText(parts[0])) parts = []
			return true
		}
		}
		return false
	}

	function _selectNextPart(direction: int) {
		const names = [...new Set(editedWidget.partItems().map(item => item.widgetPart))]
		if (!names.length) return
		const index = names.indexOf(parts[0])
		parts = [names[index < 0 ? (direction > 0 ? 0 : names.length - 1) : (index + direction + names.length) % names.length]]
	}

	function _escape(typing: bool): bool {
		const widget = findWidget(selectedIds[0] ?? "")
		if (menu.visible) menu.close()
		else if (moveOffset || selectedIds.some(id => findWidget(id)?.manipulating || findWidget(id)?.draggingParts)) {
			for (const id of selectedIds) findWidget(id)?.cancelDrag()
			cancelMove()
		} else if (typing) widget?.forceActiveFocus()
		else if (toolbar.visible && toolbar.pickerOpen) toolbar.pickerOpen = false
		else if (parts.length) parts = []
		else if (selectedIds.length) _leave()
		else return false
		return true
	}

	function openMenu(widget: var, point: point) {
		if (!selectedIds.includes(widget.instanceId)) {
			stopEditing()
			selectedIds = [widget.instanceId]
		}
		if (widget.editing) {
			const part = widget.partAt(point)
			if (part && !parts.includes(part)) parts = [part]
		}
		widget.finishTextEditing()
		widget.forceActiveFocus()
		menu.widget = widget
		menu.place = widget.mapToItem(root, point.x, point.y)
		menu.open()
	}

	function closeMenu() { menu.close() }

	PanelPopup {
		id: menu
		property var widget: null
		property point place
		// Its size is only known once it is open.
		x: Math.max(4, Math.min(place.x, root.width - width - 4))
		y: Math.max(4, Math.min(place.y, root.height - height - root._barSpace))
		parent: root
		padding: 4
		closePolicy: QQC.Popup.CloseOnPressOutside

		contentItem: ColumnLayout {
			spacing: 0

			Repeater {
				model: menu.widget ? [
					menu.widget.editing ? { text: qsTr("Stop editing"), run: () => root.stopEditing() }
						: { text: qsTr("Edit"), run: () => root.startEditing(menu.widget) },
					menu.widget.settingsComponent ? { text: qsTr("Settings"), run: () => menu.widget.openSettings() } : null,
					{ text: qsTr("Cut"), key: "Ctrl+X", run: () => { if (root.copy()) root.remove() } },
					{ text: qsTr("Copy"), key: "Ctrl+C", run: () => root.copy() },
					{ text: qsTr("Paste"), key: "Ctrl+V", run: () => root.paste() },
					{ text: qsTr("Duplicate"), key: "Ctrl+D", run: () => root.duplicate() },
					{ text: qsTr("Remove"), key: "Delete", run: () => root.remove() },
				].filter(Boolean) : []

				MouseArea {
					id: entry
					required property var modelData
					Layout.fillWidth: true
					implicitWidth: 170
					implicitHeight: 28
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					Accessible.role: Accessible.MenuItem
					Accessible.name: modelData.text
					onClicked: {
						const run = modelData.run
						menu.close()
						run()
					}

					Rectangle {
						anchors.fill: parent
						radius: Config._.style.button.radius
						color: entry.containsMouse ? Config._.style.button.hoverBg : "transparent"
					}

					UI.Text {
						anchors.left: parent.left
						anchors.leftMargin: 8
						anchors.verticalCenter: parent.verticalCenter
						text: entry.modelData.text
					}

					UI.Text {
						anchors.right: parent.right
						anchors.rightMargin: 8
						anchors.verticalCenter: parent.verticalCenter
						text: entry.modelData.key ?? ""
						opacity: 0.6
					}
				}
			}
		}
	}

	// Beside the selection, but out of the widget where that is close, so the rest of it stays
	// in reach. It stays put while the selected text changes size under it.
	StyleToolbar {
		id: toolbar
		widget: root.editedWidget
		parts: root.parts
		visible: !!widget && !widget.textEditing && !root.moveOffset && !widget.manipulating && !widget.draggingParts
			&& (parts.length ? hasColor || hasSize : widget.customizeText || widget.customizeAppearance)

		function place() {
			if (!visible || !widget) return
			const gap = Config._.style.panel.margins
			const near = 120
			const card = widget.mapToItem(root, 0, 0)
			const outer = { left: card.x, top: card.y, right: card.x + widget.width, bottom: card.y + widget.height }
			let inner = outer
			const items = widget.partItems().filter(item => root.parts.includes(item.widgetPart))
			if (items.length) {
				const rects = items.map(item => item.mapToItem(root, 0, 0, item.width, item.height))
				inner = {
					left: Math.max(outer.left, Math.min(...rects.map(rect => rect.x))),
					top: Math.max(outer.top, Math.min(...rects.map(rect => rect.y))),
					right: Math.min(outer.right, Math.max(...rects.map(rect => rect.x + rect.width))),
					bottom: Math.min(outer.bottom, Math.max(...rects.map(rect => rect.y + rect.height))),
				}
			}
			const above = (inner.top - outer.top < near ? outer.top : inner.top) - gap - height
			const below = (outer.bottom - inner.bottom < near ? outer.bottom : inner.bottom) + gap
			x = Math.max(gap, Math.min((inner.left + inner.right - width) / 2, root.width - width - gap))
			y = above >= root._barSpace ? above : Math.max(root._barSpace, Math.min(below, root.height - height - root._barSpace))
			if (!pickerOpen || above >= root._barSpace) return
			// The picker is too tall to leave much of the widget in view, so it goes to the side.
			const right = outer.right + gap
			const left = outer.left - gap - width
			if (right + width > root.width - gap && left < gap) return
			x = right + width > root.width - gap ? left : right
			y = Math.max(root._barSpace, Math.min(inner.top, root.height - height - root._barSpace))
		}

		onVisibleChanged: Qt.callLater(place)
		onPartsChanged: Qt.callLater(place)
		onWidgetChanged: Qt.callLater(place)
		onWidthChanged: Qt.callLater(place)
		onHeightChanged: Qt.callLater(place)
	}
}
