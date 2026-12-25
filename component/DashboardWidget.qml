import QtQuick
import QtQuick.Effects
import qs

// Base card for a widget hosted in `window/WidgetOverlay.qml`; `widget/dashboard/*.qml`
// widgets extend this and fill the default slot.
// The overlay assigns the instance ID, type, and layout index.
Item {
	id: root

	property string instanceId: ""
	property string widgetType: ""
	property real preferredContentHeight: 180
	property real minimumContentWidth: Math.min(implicitWidth, 160)
	property real minimumContentHeight: Math.min(preferredContentHeight, 100)
	property bool customizeText: false
	property bool customizeAppearance: true
	property list<var> settingsFields: []
	property Component settingsComponent: customizeAppearance || settingsFields.length ? standardSettings : null
	property Component headerAction
	signal settingsButtonClicked()
	signal settingsRequested(Item anchorItem)
	signal resizeCommitted()
	property real extraHeightAfterResize: 0
	property var settingsPreview: ({})
	readonly property var settings: Object.assign({}, _instance?.settings, settingsPreview)
	property bool edgeToEdge: false
	property int contentMargins: Config._.style.panel.margins
	// fallback grid slot used only until the widget has a persisted/dragged position
	property int index: 0

	default property alias content: contentArea.data

	readonly property var _instance: Config.widgetInstance(instanceId)
	readonly property var _fallbackGeometry: Config.widgetGeometry({ type: widgetType }, index)
	readonly property bool managed: instanceId !== ""
	readonly property bool manipulating: editBar.pressed || resizeMouseArea.pressed
	readonly property bool controlsVisible: managed && (cardHover.hovered || activeFocus || manipulating)
	property real controlsOpacity: controlsVisible ? 1 : 0
	readonly property real cardChromeHeight: managed
		? Config.widgetHeaderHeight + Math.max(0, resizeHandle.height - contentMargins) : 0
	z: manipulating ? 3 : 0

	function configuredTextSize(fallback = Config._.style.widget.fontSize) {
		const size = Number(settings.textSize)
		return customizeText && size >= 6 && size <= 50 ? size : fallback
	}

	function configuredColor(key, fallback) {
		const value = settings[key]
		return typeof value === "string" && /^#(?:[\da-f]{6}|[\da-f]{8})$/i.test(value) ? value : fallback
	}

	Component {
		id: standardSettings
		WidgetSettings {
			fields: root.settingsFields.concat(
				root.customizeText ? [
					{ key: "textSize", label: qsTr("Text size (pt)"), type: "size", placeholder: qsTr("Theme default") },
					{ key: "textColor", label: qsTr("Text color"), type: "color", placeholder: qsTr("#RRGGBB or #AARRGGBB") },
				] : [],
				root.customizeAppearance ? [
					{ key: "panelColor", label: qsTr("Background color"), type: "color", placeholder: qsTr("#RRGGBB or #AARRGGBB") },
				] : [])
		}
	}

	Behavior on controlsOpacity {
		enabled: !Config._.reducedMotion
		NumberAnimation {
			duration: Config._.style.button.animationDuration
			easing.type: Easing.OutCubic
		}
	}

	visible: instanceId === "" || !!_instance

	implicitWidth: 240
	implicitHeight: preferredContentHeight + cardChromeHeight
	width: resizeMouseArea.pendingSize?.width ?? _instance?.width ?? implicitWidth
	height: resizeMouseArea.pendingSize?.height ?? (_instance?.height != null
		? Math.max(_instance.height + extraHeightAfterResize, minimumContentHeight + cardChromeHeight) : implicitHeight)

	Behavior on height {
		enabled: root.managed && !Config._.reducedMotion && !resizeMouseArea.pressed && !resizeMouseArea.pendingSize
		NumberAnimation { duration: Config._.style.button.animationDuration; easing.type: Easing.OutCubic }
	}

	x: editBar.pendingPosition?.x ?? _instance?.x ?? _fallbackGeometry.x
	y: editBar.pendingPosition?.y ?? _instance?.y ?? _fallbackGeometry.y

	function savePosition() {
		Config.updateWidgetInstance(instanceId, { x: root.x, y: root.y, width: root.width, height: root.height })
	}

	Rectangle {
		id: cardSurface
		anchors.fill: parent
		anchors.topMargin: root.managed && !root.edgeToEdge ? Config.widgetHeaderHeight : 0
		radius: Config._.style.panel.radius
		color: root.customizeAppearance ? root.configuredColor("panelColor", Config._.style.panel.bg) : Config._.style.panel.bg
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

	MouseArea {
		anchors.fill: parent
		// Plain text and empty space on the card still belong to the widget.
	}

	HoverHandler {
		id: cardHover
	}

	Item {
		id: contentArea
		anchors.fill: cardSurface
		anchors.margins: root.contentMargins
		anchors.bottomMargin: root.managed && !root.edgeToEdge ? Math.max(root.contentMargins, resizeHandle.height) : root.contentMargins
		clip: true
	}

	MouseArea {
		id: editBar
		visible: root.managed
		hoverEnabled: true
		anchors { left: parent.left; top: parent.top; right: parent.right }
		height: Config.widgetHeaderHeight - Math.min(6, Config._.style.button.margins)
		opacity: root.controlsOpacity
		cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
		property var pendingPosition: null
		property point pressOffset

		function finishMove() {
			if (!pendingPosition) return
			Config.updateWidgetInstance(root.instanceId, { x: root.x, y: root.y })
			pendingPosition = null
		}

		onPressed: event => pressOffset = mapToItem(root, event.x, event.y)
		onPositionChanged: event => {
			if (!pressed) return
			const pointer = mapToItem(root.parent, event.x, event.y)
			pendingPosition = Qt.point(
				Math.max(0, Math.min(pointer.x - pressOffset.x, root.parent.width - root.width)),
				Math.max(0, Math.min(pointer.y - pressOffset.y, root.parent.height - root.height))
			)
		}
		onReleased: finishMove()
		onCanceled: finishMove()

		Rectangle {
			anchors.fill: parent
			radius: Config._.style.button.radius
			color: Config._.style.panel.bg
			border.color: Config._.style.panel.outline
			border.width: Config._.style.widget.border
		}

		Text {
			anchors.left: parent.left
			anchors.leftMargin: 8
			anchors.right: actions.left
			anchors.verticalCenter: parent.verticalCenter
			text: Config.widgetDefinition(root.widgetType)?.label ?? root.widgetType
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
					toolTip: qsTr("Widget settings")
					Accessible.name: toolTip
					onClicked: {
						root.settingsButtonClicked()
						root.settingsRequested(settingsAnchor)
					}
				}
			}

			HoverIcon {
				source: Config.iconUrl("flat/close.svg")
				size: editBar.height
				maxSize: 14
				toolTip: qsTr("Remove widget")
				Accessible.name: toolTip
				onClicked: Config.removeWidgetInstance(root.instanceId)
			}
		}
	}

	Item {
		id: resizeHandle
		visible: root.managed
		opacity: root.controlsOpacity
		width: 18
		height: Config.widgetResizeGutterHeight
		anchors.right: parent.right
		anchors.bottom: parent.bottom

		readonly property color gripColor: resizeMouseArea.containsMouse || resizeMouseArea.pressed
			? Config._.style.panel.fg : Config._.style.secondaryFg

		Rectangle {
			width: 10
			height: 1
			radius: 0.5
			x: 3
			y: 8
			rotation: -45
			color: resizeHandle.gripColor
		}

		Rectangle {
			width: 5
			height: 1
			radius: 0.5
			x: 8
			y: 10
			rotation: -45
			color: resizeHandle.gripColor
		}

		MouseArea {
			id: resizeMouseArea
			anchors.fill: parent
			hoverEnabled: true
			cursorShape: Qt.SizeFDiagCursor
			property point origin
			property size initialSize
			property var pendingSize: null

			function finishResize() {
				if (!pendingSize) return
				root.savePosition()
				root.resizeCommitted()
				pendingSize = null
			}
			onPressed: event => {
				origin = mapToItem(root.parent, event.x, event.y)
				initialSize = Qt.size(root.width, root.height)
			}
			onPositionChanged: event => {
				if (!pressed) return
				const pointer = mapToItem(root.parent, event.x, event.y)
				pendingSize = Qt.size(
					Math.max(root.minimumContentWidth, Math.min(initialSize.width + pointer.x - origin.x, root.parent.width - root.x)),
					Math.max(root.minimumContentHeight + root.cardChromeHeight, Math.min(initialSize.height + pointer.y - origin.y, root.parent.height - root.y))
				)
			}
			onReleased: finishResize()
			onCanceled: finishResize()
		}
	}
}
