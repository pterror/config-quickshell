import QtQuick
import QtQuick.Effects
import qs

Rectangle {
	id: root

	signal dismissed()
	property real maxHeight: 460
	readonly property var style: Config._.style.panel

	function focusSearch(text = "") { content.focusSearch(text) }

	implicitWidth: 580
	implicitHeight: content.expanded ? maxHeight : content.implicitHeight + 2 * style.margins
	clip: true

	Behavior on implicitHeight {
		enabled: !Config._.reducedMotion
		NumberAnimation { duration: Config._.style.button.animationDuration; easing.type: Easing.OutCubic }
	}

	color: Config._.style.dashboard.bg
	radius: style.radius
	border.color: style.outline
	border.width: Config._.style.widget.border
	layer.enabled: true
	layer.effect: MultiEffect {
		shadowEnabled: true
		shadowColor: Config._.style.glass.shadowColor
		shadowBlur: Config._.style.glass.shadowBlur
		shadowVerticalOffset: Config._.style.glass.shadowVerticalOffset
		shadowHorizontalOffset: Config._.style.glass.shadowHorizontalOffset
	}

	MouseArea { anchors.fill: parent }

	LauncherContent {
		id: content
		anchors.fill: parent
		anchors.margins: root.style.margins
		collapseEmptyResults: true
		focusOnOpen: true
		onDismissed: root.dismissed()
	}
}
