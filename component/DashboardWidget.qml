import QtQuick
import QtQuick.Effects
import qs
import qs.component as UI

// Base card for a widget hosted in `window/WidgetOverlay.qml`; `widget/dashboard/*.qml`
// widgets extend this and fill the default slot.
// The overlay assigns the instance ID, type, layout index, and editor.
//
// The widget is live until its editor starts editing it. Then the card takes all the clicks and
// passes them on as clicks on the widget's parts, the items that declare a `widgetPart` as
// WidgetText does. The style of parts is saved in `settings.parts`, unless a widget overrides
// `partStyle` and `savePartStyles`.
//
// Content sizes are at a scale of 1. Dragging a corner changes the scale of everything in the
// card, and `minimumContentWidth` and `minimumContentHeight` say how much room the content needs.
// The card grows to that, and once it fills the screen, the content is scaled down instead.
Item {
	id: root

	property string instanceId: ""
	property string widgetType: ""
	property real preferredContentHeight: 180
	property real minimumContentWidth: Math.min(implicitWidth, 160)
	property real minimumContentHeight: Math.min(preferredContentHeight, 100)
	property bool customizeText: false
	property bool customizeAppearance: true
	// Whether text can be aligned with `settings.alignment`.
	property bool customizeAlignment: false
	// The size that `settings.textSize` replaces.
	property real defaultTextSize: Config._.style.widget.fontSize
	property list<var> settingsFields: []
	property Component settingsComponent: settingsFields.length ? standardSettings : null
	property Component headerAction
	signal settingsButtonClicked()
	signal settingsRequested(Item anchorItem)
	// Saved together with the size when the user changes it.
	property var resizeExtras: ({})
	property real extraHeightAfterResize: 0
	// Changes to the settings that are shown but not saved yet.
	property var settingsPreview: ({})
	readonly property var settings: Object.assign({}, _instance?.settings, settingsPreview)
	property bool edgeToEdge: false
	property int contentMargins: Config._.style.panel.margins
	// fallback grid slot used only until the widget has a persisted/dragged position
	property int index: 0

	property var editor: null
	// The editor fills the area the card has to stay within. The parent may be a loader of the
	// card's own size instead.
	readonly property Item area: editor
	readonly property bool selected: editor?.selectedIds.includes(instanceId) ?? false
	readonly property bool editing: managed && editor?.editingId === instanceId
	readonly property var selectedParts: editing ? editor.parts : []
	// Set while a text in the content is being edited, which then gets the clicks.
	property bool textEditing: false
	// Whether parts can be dragged. See `dragParts`.
	property bool partsMovable: false
	// Tells whether a part's name still means the same part. Only for movable parts.
	property string partsLayout: ""

	default property alias content: contentArea.data
	readonly property alias contentItem: contentArea

	readonly property var _instance: Config.widgetInstance(instanceId)
	readonly property var _fallbackGeometry: Config.widgetGeometry({ type: widgetType }, index)
	readonly property bool managed: instanceId !== ""
	readonly property bool manipulating: !!_resize || selected && !!editor?.moveOffset
	readonly property bool controlsVisible: managed && (cardHover.hovered || selected || manipulating)
	property real controlsOpacity: controlsVisible ? 1 : 0
	// The geometry during a resize, as { x, y, width, height, scale }.
	property var _resize: null
	readonly property rect cardRect: Qt.rect(cardSurface.x, cardSurface.y, cardSurface.width, cardSurface.height)
	readonly property real headerSpace: managed && !edgeToEdge ? Config.widgetHeaderHeight : 0
	// Whether to keep the content clear of the resize grip in the corner.
	property bool gripSpace: true
	readonly property real _gutter: managed && gripSpace && !edgeToEdge ? Math.max(0, Config.widgetResizeGutterHeight - contentMargins) : 0
	readonly property real _neededWidth: Math.max(1, minimumContentWidth)
	readonly property real _neededHeight: Math.max(1, minimumContentHeight + _gutter)
	readonly property real savedScale: {
		const scale = _resize?.scale ?? _instance?.scale
		return typeof scale === "number" && scale >= 0.1 && scale <= 20 ? scale : 1
	}
	// The card has the room for the saved scale unless the screen, or a resize, limits it. Going by
	// those instead of the card's size keeps this from depending on the content's own height.
	readonly property real contentScale: Math.max(0.05, Math.min(savedScale,
		(_resize?.width ?? area?.width ?? Infinity) / _neededWidth,
		((_resize?.height ?? area?.height ?? Infinity) - headerSpace) / _neededHeight))
	readonly property real _targetWidth: _resize?.width ?? Math.max(_instance?.width ?? implicitWidth,
		Math.min(_neededWidth * savedScale, area?.width ?? Infinity))
	readonly property real _targetHeight: _resize?.height ?? Math.max(
		_instance?.height != null ? _instance.height + extraHeightAfterResize * savedScale : implicitHeight,
		Math.min(headerSpace + _neededHeight * savedScale, area?.height ?? Infinity))

	// Later widgets cover earlier ones, also when undo brings one back.
	z: manipulating || editing ? 3 : index / 1000
	visible: instanceId === "" || !!_instance

	implicitWidth: 240
	implicitHeight: headerSpace + (preferredContentHeight + _gutter) * savedScale
	width: _targetWidth
	height: _targetHeight
	x: _resize?.x ?? _place(_instance?.x ?? _fallbackGeometry.x, editor?.moveOffset?.x, width, area?.width)
	y: _resize?.y ?? _place(_instance?.y ?? _fallbackGeometry.y, editor?.moveOffset?.y, height, area?.height)

	Behavior on height {
		enabled: root.managed && !Config._.reducedMotion && !root._resize && !handles.pressed
		NumberAnimation { duration: Config._.style.button.animationDuration; easing.type: Easing.OutCubic }
	}

	Behavior on controlsOpacity {
		enabled: !Config._.reducedMotion
		NumberAnimation {
			duration: Config._.style.button.animationDuration
			easing.type: Easing.OutCubic
		}
	}

	// Keeps a widget that grew, or was placed on a larger screen, within this one.
	function _place(position, offset, size, available) {
		return Math.max(0, Math.min(position + (selected ? offset ?? 0 : 0), (available ?? Infinity) - size))
	}

	function _size(value) {
		const size = Number(value)
		return size >= 4 && size <= 400 ? size : undefined
	}

	// Resolves a saved color, which is "#RRGGBB", "#AARRGGBB", or the path of a theme color such
	// as "style.accentFg". Returns undefined for anything else.
	function savedColor(value) {
		if (typeof value !== "string") return undefined
		if (/^#(?:[\da-f]{6}|[\da-f]{8})$/i.test(value)) return value
		const color = /^style(?:\.\w+)+$/.test(value) ? Config.get(value) : undefined
		return color?.hslHue !== undefined ? color : undefined
	}

	function configuredTextSize(fallback = defaultTextSize) {
		return customizeText ? _size(settings.textSize) ?? fallback : fallback
	}

	function configuredColor(key, fallback) {
		return savedColor(settings[key]) ?? fallback
	}

	// The { color, size } the user gave a part, if any.
	function partStyle(part: string): var {
		return settings.parts?.[part] ?? ({})
	}

	function partSize(part: string, fallback: real): real {
		return _size(partStyle(part).size) ?? fallback
	}

	function partColor(part: string, fallback: color): color {
		return savedColor(partStyle(part).color) ?? configuredColor("textColor", fallback)
	}

	// Changes some of the color and size of parts. An undefined value returns to the default.
	// A preview is only shown, until the next call.
	function savePartStyles(names: var, change: var, preview: bool) {
		const parts = Object.assign({}, _instance?.settings?.parts)
		for (const name of names) {
			const style = Object.assign({}, parts[name], change)
			for (const key of Object.keys(style)) if (style[key] === undefined) delete style[key]
			if (Object.keys(style).length) parts[name] = style
			else delete parts[name]
		}
		saveSettings({ parts: Object.keys(parts).length ? parts : undefined }, preview)
	}

	function saveSettings(changes: var, preview = false) {
		if (preview) {
			settingsPreview = changes
			return
		}
		const next = Object.assign({}, _instance?.settings, changes)
		for (const key of Object.keys(next)) if (next[key] === undefined) delete next[key]
		if (JSON.stringify(next) !== JSON.stringify(_instance?.settings ?? {}))
			Config.updateWidgetInstance(instanceId, { settings: next })
		settingsPreview = ({})
	}

	function partItems(item = contentArea): var {
		const found = []
		for (const child of item.children) {
			if (!child.visible) continue
			if (child.widgetPart) found.push(child)
			found.push(...partItems(child))
		}
		return found
	}

	function partAt(point: point): string {
		return partItems().reverse().find(item => item.contains(item.mapFromItem(root, point)))?.widgetPart ?? ""
	}

	// Starts editing the text at a point as text, or a new one if there is none and `add` is set.
	// Returns whether it did.
	function editTextAt(point: point, add: bool): bool { return false }
	function editPartText(part: string): bool { return false }
	function finishTextEditing() {}

	// Moves the selected parts while they are dragged, with both points in the content's
	// coordinates. `dropParts` ends it.
	function dragParts(from: point, to: point) {}
	function dropParts(cancel: bool) {}

	// Lets a widget use a key while it is selected but not being edited. Returns whether it did.
	function handleKey(event: var): bool { return false }
	// Whether a right click at a point belongs to the content instead of opening the menu.
	function ownsRightClick(point: point): bool { return false }

	function openSettings() {
		settingsButtonClicked()
		settingsRequested(settingsAnchor.visible ? settingsAnchor : editBar)
	}

	function cancelDrag() {
		_resize = null
		body.cancelDrag()
		editBar.cancelDrag()
		handles.canceled = true
	}

	Component {
		id: standardSettings
		WidgetSettings { fields: root.settingsFields }
	}

	Rectangle {
		id: cardSurface
		anchors.fill: parent
		anchors.topMargin: root.headerSpace
		radius: Config._.style.panel.radius
		color: root.customizeAppearance ? root.configuredColor("panelColor", Config._.style.dashboard.bg) : Config._.style.dashboard.bg
		border.width: Config._.style.widget.border
		border.color: root.manipulating ? Config._.style.glass.borderHover : Config._.style.panel.outline

		Behavior on border.color {
			enabled: !Config._.reducedMotion
			ColorAnimation { duration: Config._.style.button.animationDuration }
		}

		layer.enabled: true
		layer.effect: MultiEffect {
			shadowEnabled: true
			shadowColor: Config._.style.glass.shadowColor
			shadowBlur: Config._.style.glass.shadowBlur
			shadowVerticalOffset: Config._.style.glass.shadowVerticalOffset
			shadowHorizontalOffset: Config._.style.glass.shadowHorizontalOffset
		}
	}

	HoverHandler {
		id: cardHover
	}

	// Turns presses into clicks and drags for the editor.
	component PointerArea: MouseArea {
		id: area
		property bool selectsParts: false
		property point origin
		property string part: ""
		property bool dragging: false
		property bool canceled: false
		// The release after a double click isn't another click.
		property bool doubleClicked: false

		function cancelDrag() {
			if (dragging && part && root.partsMovable) root.dropParts(true)
			dragging = false
			canceled = true
		}

		function contentPoint(point) {
			return contentArea.mapFromItem(root.parent, point)
		}

		onPressed: event => {
			origin = mapToItem(root.parent, event.x, event.y)
			dragging = false
			canceled = false
			doubleClicked = false
			part = selectsParts && root.editing ? root.partAt(mapToItem(root, event.x, event.y)) : ""
			if (selectsParts && root.editing) root.editor.pressPart(root, part, event.modifiers)
		}
		onPositionChanged: event => {
			if (!pressed || canceled || doubleClicked) return
			const pointer = mapToItem(root.parent, event.x, event.y)
			if (!dragging && Math.hypot(pointer.x - origin.x, pointer.y - origin.y) < Qt.styleHints.startDragDistance / 2) return
			dragging = true
			if (part && root.partsMovable) root.dragParts(contentPoint(origin), contentPoint(pointer))
			else root.editor?.moveBy(root, pointer.x - origin.x, pointer.y - origin.y)
		}
		onReleased: event => {
			if (canceled || doubleClicked) return
			if (!dragging) root.editor?.click(root, part, event.modifiers)
			else if (part && root.partsMovable) root.dropParts(false)
			else root.editor?.finishMove()
			dragging = false
		}
		onCanceled: {
			cancelDrag()
			root.editor?.cancelMove()
		}
		onDoubleClicked: event => {
			doubleClicked = true
			root.editor?.doubleClick(root, mapToItem(root, event.x, event.y))
		}
	}

	// Below the content, this gets the presses that no control wants. While editing it covers it.
	PointerArea {
		id: body
		anchors.fill: parent
		z: root.editing && !root.textEditing ? 2 : 0
		selectsParts: true
	}

	Item {
		z: 1
		x: cardSurface.x
		y: cardSurface.y
		width: cardSurface.width / root.contentScale
		height: cardSurface.height / root.contentScale
		scale: root.contentScale
		transformOrigin: Item.TopLeft

		Item {
			id: contentArea
			anchors.fill: parent
			anchors.margins: root.contentMargins
			anchors.bottomMargin: root.contentMargins + root._gutter
			clip: true
		}
	}

	Rectangle {
		anchors.fill: cardSurface
		z: 2
		visible: root.selected
		color: "transparent"
		radius: cardSurface.radius
		border.color: Config._.style.selection.outline
		border.width: root.editing ? 2 : 1
	}

	Item {
		id: handles
		anchors.fill: cardSurface
		z: 3
		visible: root.managed
		opacity: root.controlsOpacity
		property bool pressed: false
		property bool canceled: false

		// Each one drags the edges at `side`, where -1 is the left or top one.
		Repeater {
			model: [[0, -1], [0, 1], [-1, 0], [1, 0], [-1, -1], [1, -1], [-1, 1], [1, 1]].map(side => Qt.point(...side))

			MouseArea {
				id: handle
				required property point modelData
				readonly property bool corner: modelData.x !== 0 && modelData.y !== 0
				property point origin
				property var initial

				width: corner ? 14 : modelData.x ? 5 : parent.width - 28
				height: corner ? 14 : modelData.y ? 5 : parent.height - 28
				x: modelData.x < 0 ? 0 : modelData.x > 0 ? parent.width - width : 14
				y: modelData.y < 0 ? 0 : modelData.y > 0 ? parent.height - height : 14
				hoverEnabled: true
				cursorShape: !modelData.y ? Qt.SizeHorCursor : !modelData.x ? Qt.SizeVerCursor
					: modelData.x === modelData.y ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor

				function resized(dx, dy) {
					const { x, y, width, height, scale } = initial
					const cardHeight = height - root.headerSpace
					const roomX = modelData.x < 0 ? x + width : root.area.width - x
					const roomY = modelData.y < 0 ? y + height : root.area.height - y
					let nextWidth = width
					let nextHeight = height
					let nextScale = root.savedScale
					if (corner) {
						// The pointer's position along the diagonal.
						const factor = Math.max(80 / width, 32 / cardHeight, 0.25 / scale, Math.min(
							((width + dx * modelData.x) * width + (cardHeight + dy * modelData.y) * cardHeight)
								/ (width * width + cardHeight * cardHeight),
							roomX / width, (roomY - root.headerSpace) / cardHeight, 12 / scale))
						nextWidth = width * factor
						nextHeight = root.headerSpace + cardHeight * factor
						nextScale = scale * factor
					} else {
						const minimum = Math.max(48, root._neededWidth * nextScale)
						if (modelData.x) nextWidth = Math.max(minimum, Math.min(width + dx * modelData.x, roomX))
						if (modelData.y) nextHeight = Math.max(root.headerSpace + root._neededHeight * nextScale,
							Math.min(height + dy * modelData.y, roomY))
					}
					return {
						x: modelData.x < 0 ? x + width - nextWidth : x,
						y: modelData.y < 0 ? y + height - nextHeight : y,
						width: nextWidth, height: nextHeight, scale: nextScale,
					}
				}

				onPressed: event => {
					handles.pressed = true
					handles.canceled = false
					origin = mapToItem(root.parent, event.x, event.y)
					initial = { x: root.x, y: root.y, width: root._targetWidth, height: root._targetHeight, scale: root.contentScale }
				}
				onPositionChanged: event => {
					if (!pressed || handles.canceled) return
					const pointer = mapToItem(root.parent, event.x, event.y)
					if (!root._resize && pointer.x === origin.x && pointer.y === origin.y) return
					root._resize = resized(pointer.x - origin.x, pointer.y - origin.y)
				}
				onReleased: {
					handles.pressed = false
					if (!root._resize) return
					const patch = Object.assign({}, root._resize, root.resizeExtras)
					if (patch.scale === 1 && root._instance?.scale === undefined) delete patch.scale
					Config.updateWidgetInstance(root.instanceId, patch)
					root._resize = null
				}
				onCanceled: {
					handles.pressed = false
					root._resize = null
				}

				Rectangle {
					anchors.centerIn: parent
					visible: handle.corner && root.selected
					width: 7
					height: 7
					color: "white"
					border.color: Config._.style.selection.outline
				}
			}
		}

		Item {
			id: grip
			visible: !root.selected
			width: 18
			height: Config.widgetResizeGutterHeight
			anchors.right: parent.right
			anchors.bottom: parent.bottom

			Repeater {
				model: [Qt.rect(3, 8, 10, 1), Qt.rect(8, 10, 5, 1)]

				Rectangle {
					required property rect modelData
					x: modelData.x
					y: modelData.y
					width: modelData.width
					height: modelData.height
					radius: 0.5
					rotation: -45
					color: Config._.style.secondaryFg
				}
			}
		}
	}

	PointerArea {
		id: editBar
		z: 4
		visible: root.managed
		hoverEnabled: true
		anchors { left: parent.left; top: parent.top; right: parent.right }
		height: Config.widgetHeaderHeight - Math.min(6, Config._.style.button.margins)
		opacity: root.controlsOpacity
		cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

		Rectangle {
			anchors.fill: parent
			radius: Config._.style.button.radius
			color: Config._.style.dashboard.bg
			border.color: root.editing ? Config._.style.selection.outline : Config._.style.panel.outline
			border.width: Config._.style.widget.border
		}

		UI.Text {
			anchors.margins: 0
			anchors.left: parent.left
			anchors.leftMargin: 8
			anchors.right: actions.left
			anchors.verticalCenter: parent.verticalCenter
			readonly property string label: Config.widgetDefinition(root.widgetType)?.label ?? root.widgetType
			uiText: root.editing ? qsTr("Editing %1").arg(label.toLowerCase()) : label
			color: Config._.style.panel.fg
			font.family: Config._.font.family
			font.pointSize: Config._.style.widget.fontSize
			elide: Text.ElideRight
		}

		Row {
			id: actions
			anchors.right: parent.right
			anchors.rightMargin: 4
			anchors.verticalCenter: parent.verticalCenter
			spacing: 2

			UI.PanelButton {
				visible: root.editing
				height: editBar.height
				topPadding: 0
				bottomPadding: 0
				focusPolicy: Qt.NoFocus
				text: qsTr("Done")
				onClicked: root.editor.stopEditing()
			}

			Loader {
				active: !!root.headerAction
				visible: active
				width: active ? editBar.height : 0
				height: editBar.height
				sourceComponent: root.headerAction
			}

			Item {
				id: settingsAnchor
				visible: !!root.settingsComponent
				width: editBar.height
				height: editBar.height

				HoverIcon {
					anchors.fill: parent
					source: Config.iconUrl("flat/settings.svg")
					size: settingsAnchor.width
					maxSize: 16
					toolTip: Config.speak(qsTr("Widget settings"))
					Accessible.name: toolTip
					onClicked: root.openSettings()
				}
			}

			HoverIcon {
				source: Config.iconUrl("flat/close.svg")
				size: editBar.height
				maxSize: 14
				toolTip: Config.speak(qsTr("Remove widget"))
				Accessible.name: toolTip
				onClicked: root.editor ? root.editor.removeWidgets([root.instanceId]) : Config.removeWidgetInstance(root.instanceId)
			}
		}
	}

	// Sees every press before the content does, without taking left ones.
	Item {
		anchors.fill: parent
		z: 5
		visible: root.managed

		PointHandler {
			acceptedButtons: Qt.LeftButton
			onActiveChanged: if (active) root.editor?.press(root, point.modifiers)
		}

		MouseArea {
			anchors.fill: parent
			acceptedButtons: Qt.RightButton
			onPressed: event => {
				if (root.ownsRightClick(mapToItem(root, event.x, event.y))) event.accepted = false
			}
			onClicked: event => root.editor?.openMenu(root, mapToItem(root, event.x, event.y))
		}
	}
}
