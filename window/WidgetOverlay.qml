import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.io
import qs.component
import qs.component as UI
import qs.widget.dashboard
import qs

// Hosts desktop-gadget-style widget instances from `Config._.widgets.instances`.
// One fullscreen layer-shell host per screen; input is shaped to the actual widget items
// via `mask`, matching the way the shell already handles sparse decorative surfaces.
Item {
	id: root
	property list<var> extraGrabWindows: []
	property Component presentationComponent
	property bool presentationActive: false
	property list<string> presentationHiddenWidgetTypes: []
	signal dismissRequested()

	property ShellScreen openingScreen: null
	readonly property bool isBackground: Config._.widgets.mode === "background"
	readonly property bool widgetsVisible: isBackground || Config._.widgets.visible
	readonly property var widgetScreens: Config._.widgetsAcrossAllScreens
		? Array.from(Quickshell.screens) : [Config.screens.primary].filter(Boolean)
	readonly property ShellScreen presentationScreen: presentationActive
		? openingScreen ?? Compositor.focusedScreen ?? Config.screens.primary : null

	visible: false

	onPresentationActiveChanged: {
		openingScreen = presentationActive ? Compositor.focusedScreen ?? Config.screens.primary : null
	}

	Connections {
		target: Compositor
		enabled: root.presentationActive
		function onFocusedWorkspaceChanged() { root.dismissRequested() }
		function onFocusedScreenChanged() {
			if (Compositor.focusedScreen && Compositor.focusedScreen !== root.openingScreen)
				root.dismissRequested()
		}
	}

	function managerInstance() {
		const instances = Config._.widgets.instances ?? []
		for (let i = instances.length - 1; i >= 0; --i) {
			if (instances[i].type === "WidgetPaletteWidget") return instances[i]
		}
		return null
	}

	WidgetComponents { id: widgetComponents }

	Variants {
		model: root.presentationScreen && !root.widgetScreens.includes(root.presentationScreen)
			? root.widgetScreens.concat([root.presentationScreen]) : root.widgetScreens

		Scope {
			required property var modelData

			PanelWindow {
				id: window
				readonly property var layerShell: window.WlrLayershell
				readonly property bool presenting: modelData === root.presentationScreen
				readonly property var style: Config._.style
				property bool pickerOpen: false

				function openSettings(widget, anchorItem) {
					if (settingsPopup.showing && settingsPopup.widget === widget
						&& settingsPopup.anchor === anchorItem) {
						settingsPopup.close()
						return
					}
					const position = anchorItem.mapToItem(canvas, 0, 0)
					settingsPopup.anchorRect = Qt.rect(position.x, position.y, anchorItem.width, anchorItem.height)
					settingsPopup.anchor = anchorItem
					settingsPopup.parent = widget
					settingsPopup.parentOrigin = widget.mapToItem(canvas, 0, 0)
					settingsPopup.savePreview()
					settingsPopup.widget = widget
					// Resolve the loaded form size before positioning the popup at a screen edge.
					settingsLoader.item?.prepare?.()
					settingsLoader.item?.ensurePolished()
					settingsPopup.contentItem.ensurePolished()
					settingsPopup.open()
				}

				function findWidget(instanceId) {
					const manager = managerLoader.item
					return widgetItemsById[instanceId] ?? (manager?.instanceId === instanceId ? manager : null)
				}

				function focusSearch(text = "") {
					if (presenting) presentationLoader.item?.focusSearch?.(text)
				}

				onPresentingChanged: if (!presenting) {
					widgetEditor.clear()
					pickerOpen = false
					settingsPopup?.close()
				}

				screen: modelData
				color: presenting ? style.glass.shadowColor : "transparent"
				exclusionMode: ExclusionMode.Ignore
				Binding {
					target: window
					property: "focusable"
					value: window.presenting
					when: !window.layerShell
				}
				Binding {
					target: window.layerShell
					property: "layer"
					value: root.isBackground && !window.presenting ? WlrLayer.Background : WlrLayer.Overlay
					when: !!window.layerShell
				}
				Binding {
					target: window.layerShell
					property: "keyboardFocus"
					value: window.presenting && !Compositor.isHyprland ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
					when: !!window.layerShell
				}
				anchors { top: true; bottom: true; left: true; right: true }
				visible: presenting || (root.widgetScreens.includes(modelData)
					&& (root.presentationActive ? root.isBackground : root.widgetsVisible))
				mask: presenting ? null : maskRoot

				HyprlandFocusGrab {
					active: window.presenting && Compositor.isHyprland
					windows: [window].concat(root.extraGrabWindows)
					onCleared: if (window.presenting) root.dismissRequested()
				}

				Region {
					id: maskRoot
					Region { item: managerLoader.item }
					Region { item: addButton.visible ? addButton : null }
					Region { item: widgetPicker.enabled ? widgetPicker : null }
					Region { item: widgetEditor.regions[0] }
					Region { item: widgetEditor.regions[1] }
					Region { item: widgetEditor.regions[2] }
					Region { item: settingsPopup.visible ? settingsPopup.background : null }
					Region { item: settingsPopup.visible ? settingsLoader.item?.dropdownSurface ?? null : null }
				}

				Item {
					id: canvas
					anchors.fill: parent
					focus: true
					Keys.onPressed: event => {
						event.accepted = true
						if (widgetEditor.handleKey(event)) return
						const command = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)
						if (event.key === Qt.Key_Escape && window.pickerOpen) window.pickerOpen = false
						else if (event.key === Qt.Key_Escape && window.presenting) root.dismissRequested()
						// Typing goes to the search field unless something else has the keyboard.
						else if (canvas.activeFocus && window.presenting && !command && /^[^\x00-\x1f\x7f]+$/.test(event.text))
							window.focusSearch(event.text)
						else event.accepted = false
					}
					Window.onActiveFocusItemChanged: {
						for (let item = Window.activeFocusItem; item; item = item.parent)
							if (item === presentationLoader) widgetEditor.clear()
					}

					MouseArea {
						anchors.fill: parent
						z: -2
						enabled: window.presenting
						// Settled on the press, which already closes a popup.
						property bool popupOpen: false
						onPressed: popupOpen = settingsPopup.visible || widgetEditor.menuOpen
						onClicked: {
							if (popupOpen) settingsPopup.close()
							else if (window.pickerOpen) window.pickerOpen = false
							else if (widgetEditor.selectedIds.length || canvas.activeFocus) {
								widgetEditor.clear()
								canvas.forceActiveFocus()
								window.focusSearch()
							} else root.dismissRequested()
						}
					}

					Loader {
						id: managerLoader
						z: 1
						property var instance: window.visible ? root.managerInstance() : null
						active: !!instance
						sourceComponent: instance ? widgetComponents.byType.WidgetPaletteWidget : null

						onLoaded: {
							const manager = item
							manager.instanceId = Qt.binding(() => instance?.id ?? "")
							manager.widgetType = "WidgetPaletteWidget"
							manager.editor = widgetEditor
							manager.settingsRequested.connect(anchorItem => window.openSettings(manager, anchorItem))
							manager.index = Qt.binding(() => Config._widgetInstancesArray().findIndex(entry => entry.id === manager.instanceId))
							manager.revealOverlayOnAdd = Qt.binding(() => !window.presenting)
							manager.excludedWidgetTypes = Qt.binding(() =>
								window.presenting ? root.presentationHiddenWidgetTypes : [])
						}
					}

					Loader {
						id: presentationLoader
						z: 2
						anchors.top: parent.top
						anchors.topMargin: 16
						anchors.horizontalCenter: parent.horizontalCenter
						width: Math.max(0, Math.min(item?.implicitWidth ?? 580, parent.width - 32))
						height: Math.max(0, Math.min(item?.implicitHeight ?? 0, parent.height - y - 16))
						active: window.presenting && !!root.presentationComponent
						sourceComponent: root.presentationComponent
					}

					HoverItem {
						id: addButton
						z: 4
						visible: window.presenting || (!root.isBackground && root.widgetsVisible)
						anchors.right: parent.right
						anchors.bottom: parent.bottom
						anchors.margins: 16
						// Clear of the bottom bar, whose network rates are in the same corner.
						anchors.bottomMargin: Config._.style.hBar.height + window.style.panel.margins
						active: window.pickerOpen || activeFocus
						Accessible.name: pickerLabel.text
						onClicked: window.pickerOpen = !window.pickerOpen

						Text {
							id: pickerLabel
							uiText: window.pickerOpen ? qsTr("Close widget list") : qsTr("Add widgets")
						}
					}

					Loader {
						id: widgetPicker
						z: 4
						anchors.right: addButton.right
						anchors.bottom: addButton.top
						anchors.bottomMargin: window.style.panel.margins
						width: Math.max(0, Math.min(380, canvas.width - 32))
						height: Math.max(0, Math.min(360, addButton.y - 32))
						enabled: addButton.visible && window.pickerOpen
						active: enabled || opacity > 0
						opacity: enabled ? 1 : 0
						scale: enabled || Config._.reducedMotion ? 1 : 0.97
						transformOrigin: Item.BottomRight
						Behavior on scale {
							enabled: !Config._.reducedMotion
							NumberAnimation {
								duration: window.style.button.animationDuration
								easing.type: Easing.OutCubic
							}
						}
						Behavior on opacity {
							enabled: !Config._.reducedMotion
							NumberAnimation {
								duration: window.style.button.animationDuration
								easing.type: Easing.OutCubic
							}
						}

						onEnabledChanged: if (enabled) item?.focusSearch()
						onLoaded: if (enabled) item.focusSearch()

						sourceComponent: PanelSurface {
							function focusSearch() { palette.focusSearch() }

							MouseArea { anchors.fill: parent }
							WidgetPalette {
								id: palette
								anchors.fill: parent
								anchors.margins: window.style.panel.margins
								revealOverlayOnAdd: false
								excludedWidgetTypes: window.presenting ? root.presentationHiddenWidgetTypes : []
								placementScreen: window.screen
								reservedArea: presentationLoader.active
									? Qt.rect(presentationLoader.x, presentationLoader.y, presentationLoader.width, presentationLoader.height) : null
							}
						}
					}

					WidgetEditor {
						id: widgetEditor
						anchors.fill: parent
						z: 5
						findWidget: id => window.findWidget(id)
						idleFocus: canvas
						onExited: window.focusSearch()
					}
				}

				PanelPopup {
					id: settingsPopup
					function savePreview(changes = {}) {
						widget?.saveSettings(Object.assign({}, widget.settingsPreview, changes))
					}

					property bool showing: false
					property var widget: null
					property rect anchorRect
					property point parentOrigin
					property Item anchor
					readonly property int gap: window.style.panel.margins
					readonly property real rightOfWidget: (widget?.x ?? 0) + (widget?.width ?? 0) + gap
					readonly property real leftOfWidget: (widget?.x ?? 0) - width - gap
					readonly property bool fitsOnRight: rightOfWidget + width <= canvas.width - gap
					readonly property bool fitsOnLeft: leftOfWidget >= gap
					parent: canvas
					closePolicy: QQC.Popup.CloseOnEscape | QQC.Popup.CloseOnPressOutsideParent
					width: Math.max(0, Math.min(canvas.width - 2 * gap, 360))
					x: (fitsOnRight ? rightOfWidget : fitsOnLeft ? leftOfWidget
						: Math.max(gap, Math.min(anchorRect.x + anchorRect.width - width, canvas.width - width - gap))) - parentOrigin.x
					y: {
						if (fitsOnRight || fitsOnLeft)
							return Math.max(gap, Math.min(anchorRect.y, canvas.height - height - gap)) - parentOrigin.y
						const below = anchorRect.y + anchorRect.height + gap
						const above = anchorRect.y - height - gap
						if (below + height <= canvas.height - gap) return below - parentOrigin.y
						return Math.max(gap, Math.min(above, canvas.height - height - gap)) - parentOrigin.y
					}
					padding: gap
					focus: true

					contentItem: ColumnLayout {
						spacing: window.style.panel.margins

						RowLayout {
							id: settingsHeader
							Layout.fillWidth: true
							spacing: window.style.widget.margins

							UI.Text {
								Layout.fillWidth: true
								Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
								uiText: settingsLoader.item?.title
									?? qsTr("%1 settings").arg(Config.widgetDefinition(settingsPopup.widget?.widgetType ?? "")?.label ?? "")
								font.bold: true
								elide: Text.ElideRight
							}

							HoverIcon {
								source: Config.iconUrl("flat/close.svg")
								size: Config.widgetHeaderHeight
								maxSize: 14
								Layout.preferredWidth: size
								Layout.preferredHeight: size
								toolTip: Config.speak(qsTr("Close settings"))
								Accessible.name: toolTip
								onClicked: settingsPopup.close()
							}
						}

						Flickable {
							id: settingsScroll
							Layout.fillWidth: true
							Layout.preferredHeight: Math.max(0, Math.min(contentHeight,
								canvas.height - 4 * settingsPopup.gap - settingsHeader.implicitHeight))
							contentWidth: width
							contentHeight: settingsLoader.implicitHeight
							boundsBehavior: Flickable.StopAtBounds
							clip: true

							QQC.ScrollBar.vertical: QQC.ScrollBar {
								palette.mid: window.style.primaryFg
							}

							Loader {
								id: settingsLoader
								width: settingsScroll.width
								active: !!settingsPopup.widget
								sourceComponent: settingsPopup.widget?.settingsComponent ?? null
								onLoaded: item.settings = Qt.binding(() => settingsPopup.widget?.settings ?? ({}))

								Connections {
									target: settingsLoader.item
									ignoreUnknownSignals: true
									function onCloseRequested() { settingsPopup.close() }

									function onSettingPreviewed(key, value) {
										const widget = settingsPopup.widget
										if (!widget || widget.settings[key] === value) return
										widget.saveSettings(Object.assign({}, widget.settingsPreview, { [key]: value }), true)
									}
								}

								Connections {
									target: settingsLoader.item
									function onSettingChanged(key, value) {
										settingsPopup.savePreview({ [key]: value })
									}
								}
							}
						}
					}
					onAboutToShow: showing = true
					onAboutToHide: {
						savePreview()
						showing = false
					}
					onClosed: {
						settingsLoader.item?.dismissed?.()
						widget = null
						anchor = null
						parent = canvas
					}
				}

				property var widgetRegionsById: ({})
				property var widgetItemsById: ({})

				function ensureRegion(instanceId, item) {
					if (!instanceId || !item)
						return
					if (widgetRegionsById[instanceId]) {
						widgetRegionsById[instanceId].item = item
						maskRoot.changed()
						return
					}

					const region = Qt.createQmlObject(
						'import Quickshell; Region {}',
						window,
						`widgetRegion:${instanceId}`
					)
					if (!region)
						return

					region.item = item
					if (maskRoot.regions?.push)
						maskRoot.regions.push(region)

					const next = Object.assign({}, widgetRegionsById)
					next[instanceId] = region
					widgetRegionsById = next
					maskRoot.changed()
				}

				function clearDynamicWidgets() {
					for (const region of Object.values(widgetRegionsById))
						region.destroy()
					for (const item of Object.values(widgetItemsById))
						item.destroy()
					widgetRegionsById = ({})
					widgetItemsById = ({})
					maskRoot.changed()
				}

				function syncDynamicWidgets() {
					const instances = Config._widgetInstancesArray()
					const desiredIds = {}

					if (!window.visible) {
						clearDynamicWidgets()
						return
					}

					for (let i = 0; i < instances.length; ++i) {
						const instance = instances[i]
						if (instance.type === "WidgetPaletteWidget") continue
						desiredIds[instance.id] = true

						const existingItem = widgetItemsById[instance.id]
						if (existingItem) {
							existingItem.index = i
							existingItem.widgetType = instance.type
							window.ensureRegion(instance.id, existingItem)
							continue
						}

						const component = widgetComponents.byType[instance.type]
						if (!component)
							continue

						const item = component.createObject(canvas, {
							instanceId: instance.id,
							widgetType: instance.type,
							index: i,
							editor: widgetEditor,
						})
						if (!item)
							continue

						const nextItems = Object.assign({}, widgetItemsById)
						nextItems[instance.id] = item
						widgetItemsById = nextItems
						item.visible = Qt.binding(() =>
							!!Config.widgetInstance(item.instanceId)
							&& (!window.presenting || !root.presentationHiddenWidgetTypes.includes(item.widgetType)))
						item.settingsRequested.connect(anchorItem => window.openSettings(item, anchorItem))
						window.ensureRegion(instance.id, item)
					}

					for (const instanceId of Object.keys(widgetItemsById)) {
						if (desiredIds[instanceId])
							continue
						if (settingsPopup.widget === widgetItemsById[instanceId]) settingsPopup.close()
						widgetItemsById[instanceId].destroy()
						const nextItems = Object.assign({}, widgetItemsById)
						delete nextItems[instanceId]
						widgetItemsById = nextItems
						window.removeRegion(instanceId)
					}

					maskRoot.changed()
				}

				function removeRegion(instanceId) {
					const region = widgetRegionsById[instanceId]
					if (!region)
						return
					region.destroy()
					const next = Object.assign({}, widgetRegionsById)
					delete next[instanceId]
					widgetRegionsById = next
					maskRoot.changed()
				}

				Connections {
					target: Config._.widgets
					function onInstancesChanged() {
						Qt.callLater(window.syncDynamicWidgets)
					}
				}

				Component.onCompleted: {
					if (layerShell) layerShell.namespace = "shell:widgets"
					syncDynamicWidgets()
				}
				onVisibleChanged: {
					if (!visible) {
						pickerOpen = false
						settingsPopup?.close()
						widgetEditor?.clear()
					}
					Qt.callLater(syncDynamicWidgets)
				}
			}
		}
	}
}
