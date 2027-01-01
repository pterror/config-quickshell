import QtQuick
import QtQuick.Layouts
import qs.component
import qs

// Tab strip up top, selected tab's content below, crossfaded on switch.
//
// `tabs` is a plain list of { label: string, component: Component, properties?: object },
// where `properties` are set on the tab's content once it loads. Each
// component is lazy-loaded on first selection and then stays instantiated,
// so revisiting a tab preserves its state (scroll position, animations, etc).
Rectangle {
	id: root

	required property list<var> tabs // [{ label: string, component: Component }]
	property int currentIndex: 0
	// Turn this off to switch tabs some other way, as where they wouldn't fit.
	property bool showTabs: true
	property var theme: Config._.style
	property int animationDuration: Config._.reducedMotion ? 0 : theme.button.animationDuration

	color: Config._.debugFlags.debugRectangles ? "#20ff0000" : "transparent"
	border.color: Config._.debugFlags.debugRectangles ? "#80ff0000" : "transparent"
	border.width: Config._.debugFlags.debugRectangles ? 1 : 0

	// Content area has no natural size of its own — callers size the
	// TabbedView explicitly (Layout.fillWidth/fillHeight, or fixed
	// width/height) the same way they would any other container.
	implicitWidth: strip.naturalWidth
	implicitHeight: strip.implicitHeight

	function selectTab(index: int) {
		currentIndex = Math.max(0, Math.min(tabs.length - 1, index))
		buttons.itemAt(currentIndex)?.forceActiveFocus(Qt.TabFocusReason)
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: root.theme.widget.margins

		// Wraps when the tabs don't fit in one row.
		Flow {
			id: strip
			visible: root.showTabs
			readonly property real naturalWidth: {
				let width = -spacing
				for (let i = 0; i < buttons.count; ++i) width += (buttons.itemAt(i)?.width ?? 0) + spacing
				return Math.max(0, Math.ceil(width))
			}
			Layout.alignment: Qt.AlignHCenter
			Layout.preferredWidth: Math.min(root.width, naturalWidth)
			Layout.maximumWidth: root.width
			spacing: 4

			Repeater {
				id: buttons
				model: root.tabs

				Rectangle {
					id: tabButton
					required property var modelData
					required property int index
					readonly property bool selected: index === root.currentIndex
					readonly property bool hovered: mouseArea.containsMouse

					width: label.implicitWidth + root.theme.button.margins * 5
					height: label.implicitHeight + root.theme.button.margins * 3
					radius: root.theme.button.radius
					border.width: activeFocus ? Math.max(1, root.theme.button.border) : root.theme.button.border
					border.color: activeFocus ? root.theme.glass.borderHover : root.theme.button.outline
					color: tabButton.selected
						? root.theme.button.accent
						: (tabButton.hovered ? root.theme.button.hoverBg : root.theme.button.bg)

					// Tab reaches the selected tab, and the arrow keys move between tabs.
					activeFocusOnTab: selected || activeFocus
					Keys.onLeftPressed: root.selectTab(index - 1)
					Keys.onRightPressed: root.selectTab(index + 1)
					Accessible.role: Accessible.PageTab
					Accessible.name: modelData.label
					Accessible.focusable: true
					Accessible.selected: selected
					Accessible.onPressAction: root.currentIndex = index

					Behavior on color { PropertyAnimation { duration: root.animationDuration } }

					Text {
						id: label
						anchors.centerIn: parent
						uiText: tabButton.modelData.label
						theme: root.theme
						color: root.theme.button.fg
						font.bold: tabButton.selected
					}

					MouseArea {
						id: mouseArea
						anchors.fill: parent
						hoverEnabled: true
						cursorShape: Qt.PointingHandCursor
						onClicked: root.currentIndex = tabButton.index
					}
				}
			}
		}

		Item {
			id: contentArea
			Layout.fillWidth: true
			Layout.fillHeight: true
			clip: true

			Repeater {
				model: root.tabs

				Loader {
					id: tabLoader
					required property var modelData
					required property int index
					readonly property bool isCurrent: tabLoader.index === root.currentIndex
					// Once loaded, stays loaded — flips true the first time this
					// tab becomes current and never flips back.
					property bool everLoaded: false

					anchors.fill: parent
					active: tabLoader.isCurrent || tabLoader.everLoaded
					sourceComponent: tabLoader.modelData.component
					onLoaded: Object.assign(item, tabLoader.modelData.properties ?? {})
					// Only the current tab accepts input; the rest are inert
					// while they crossfade out.
					enabled: tabLoader.isCurrent
					visible: opacity > 0
					opacity: tabLoader.isCurrent ? 1 : 0

					onIsCurrentChanged: if (tabLoader.isCurrent) tabLoader.everLoaded = true
					Component.onCompleted: if (tabLoader.isCurrent) tabLoader.everLoaded = true

				}
			}
		}
	}
}
