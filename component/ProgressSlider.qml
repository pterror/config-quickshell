import QtQuick
import QtQuick.Templates as T
import qs

// A slider that looks like a progress bar, which HProgressBar and VProgressBar turn either way.
T.Slider {
	id: root

	property int animationVelocity: -1
	property int animationDuration: 500
	property color fg: Config._.style.panel.accent
	property int margins: Config._.style.panel.margins
	property int innerRadius: Config._.style.panel.innerRadius
	property alias color: track.color
	property alias radius: track.radius
	property alias border: track.border

	// Gliding towards a value, not following the pointer.
	readonly property bool _glides: !pressed && !Config._.reducedMotion

	padding: margins
	wheelEnabled: true

	background: Widget {
		id: track
		color: Config._.style.panel.bg
		radius: Config._.style.panel.radius
		border.color: root.visualFocus ? Config._.style.glass.borderHover : Config._.style.widget.outline
	}

	contentItem: Item {
		Rectangle {
			readonly property real filled: Number.isFinite(root.position) ? root.position : 0
			anchors.left: parent.left
			anchors.bottom: parent.bottom
			width: root.horizontal ? parent.width * filled : parent.width
			height: root.horizontal ? parent.height : parent.height * filled
			color: root.fg
			radius: root.innerRadius

			Behavior on width {
				enabled: root.horizontal && root._glides
				SmoothedAnimation { velocity: root.animationVelocity; duration: root.animationDuration }
			}

			Behavior on height {
				enabled: root.vertical && root._glides
				SmoothedAnimation { velocity: root.animationVelocity; duration: root.animationDuration }
			}
		}
	}
}
