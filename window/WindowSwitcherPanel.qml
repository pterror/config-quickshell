import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs
import qs.io
import qs.component
import "root:/library/Applications.mjs" as Applications

// The windows Alt+Tab chooses from, as previews in rows. WindowSwitcher has the keys.
LazyLoader {
	id: root
	active: WindowSwitcher.shown

	PanelWindow {
		id: window
		readonly property var style: Config._.style
		readonly property int margins: style.panel.margins
		readonly property int headerHeight: Math.max(iconSize, metrics.height)
		readonly property int iconSize: 20
		readonly property real maxRowWidth: (screen?.width ?? 1920) * 0.85 - 2 * margins
		readonly property real maxHeight: (screen?.height ?? 1080) * 0.85
		readonly property var layout: arrange(WindowSwitcher.windows)

		// Where each window's card goes. The previews share a height, the largest that lets every
		// row fit on the screen.
		function arrange(windows) {
			let result
			for (let previewHeight = 220; previewHeight >= 80; previewHeight -= 10) {
				result = arrangeAt(windows, previewHeight)
				if (result.height + 2 * margins <= maxHeight) break
			}
			return result
		}

		function arrangeAt(windows, previewHeight) {
			const cardHeight = headerHeight + previewHeight + 3 * margins
			const cards = []
			const rows = []
			let row = null
			for (const { width, height } of windows) {
				// The preview of a very wide window is less high than the others, to leave room beside it.
				const maxWidth = Math.min(previewHeight * 2.5, maxRowWidth - 2 * margins)
				const scale = Math.min(previewHeight / Math.max(1, height), maxWidth / Math.max(1, width))
				const preview = { width: Math.max(1, width * scale), height: Math.max(1, height * scale) }
				// Wide enough for some of the title.
				const cardWidth = Math.max(preview.width, 120) + 2 * margins
				if (!row || row.width + margins + cardWidth > maxRowWidth) {
					row = { width: -margins, cards: [] }
					rows.push(row)
				}
				const y = (rows.length - 1) * (cardHeight + margins)
				const card = { x: row.width + margins, y, width: cardWidth, preview }
				row.cards.push(card)
				cards.push(card)
				row.width += margins + cardWidth
			}
			const width = Math.max(0, ...rows.map(row => row.width))
			for (const row of rows)
				for (const card of row.cards) card.x += (width - row.width) / 2
			return { width, height: rows.length * (cardHeight + margins) - margins, cardHeight, cards }
		}

		screen: Compositor.focusedScreen
		color: "transparent"
		exclusionMode: ExclusionMode.Ignore
		implicitWidth: layout.width + 2 * margins
		implicitHeight: Math.min(layout.height + 2 * margins, maxHeight)
		Component.onCompleted: if (window.WlrLayershell) {
			window.WlrLayershell.namespace = "shell:window-switcher"
			window.WlrLayershell.layer = WlrLayer.Overlay
			window.WlrLayershell.keyboardFocus = WlrKeyboardFocus.None
		}

		FontMetrics {
			id: metrics
			font.family: Config._.font.family
			font.pointSize: window.style.widget.fontSize
		}

		PanelSurface {
			anchors.fill: parent

			// Only scrolls if there are too many windows for the screen even at the smallest size.
			Flickable {
				id: view
				anchors.fill: parent
				anchors.margins: window.margins
				contentHeight: window.layout.height
				interactive: contentHeight > height
				clip: interactive
				readonly property var selected: window.layout.cards[WindowSwitcher.selectedIndex]
				onSelectedChanged: if (selected) {
					// The window doesn't have this height yet when it opens.
					const height = window.implicitHeight - 2 * window.margins
					contentY = Math.max(selected.y + window.layout.cardHeight - height, Math.min(contentY, selected.y))
				}

				Repeater {
					model: ScriptModel { values: WindowSwitcher.windows }

					Rectangle {
						id: card
						required property var modelData
						required property int index
						readonly property var place: window.layout.cards[index]
						readonly property var app: DesktopEntries.heuristicLookup(modelData.class)
						readonly property bool selected: index === WindowSwitcher.selectedIndex
						x: place?.x ?? 0
						y: place?.y ?? 0
						width: place?.width ?? 0
						height: window.layout.cardHeight
						radius: window.style.widget.radius
						color: selected || mouse.containsMouse ? window.style.widget.hoverBg : "transparent"
						border.width: selected ? 3 : 0
						border.color: window.style.accentFg

						Image {
							id: icon
							x: window.margins
							y: window.margins + (window.headerHeight - height) / 2
							width: window.iconSize
							height: width
							sourceSize: Qt.size(width, height)
							source: Quickshell.iconPath(card.app?.icon || Applications.guessIcon(card.modelData.class), true)
							visible: source != ""
						}

						Text {
							anchors { left: icon.visible ? icon.right : parent.left; right: parent.right; margins: window.margins; verticalCenter: icon.verticalCenter }
							text: card.modelData.title || card.app?.name || card.modelData.class
							textFormat: Text.PlainText
							elide: Text.ElideRight
							maximumLineCount: 1
						}

						ClippingRectangle {
							anchors.horizontalCenter: parent.horizontalCenter
							// Centered in what the header leaves.
							y: (parent.height + window.headerHeight + window.margins - height) / 2
							width: card.place?.preview.width ?? 0
							height: card.place?.preview.height ?? 0
							radius: window.style.widget.radius
							color: window.style.widget.bg

							ScreencopyView {
								anchors.fill: parent
								captureSource: WindowIndex.matchToplevel(card.modelData.address)
								// A hidden window is only drawn again once a capture has taken what it drew last, so its
								// first frame is an old one.
								live: true
							}
						}

						MouseArea {
							id: mouse
							anchors.fill: parent
							hoverEnabled: true
							onClicked: WindowSwitcher.choose(card.modelData)
						}
					}
				}
			}
		}
	}
}
