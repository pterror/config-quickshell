import Quickshell
import QtQuick
import qs
import qs.component

Rectangle {
	id: root
	property alias source: image.source
	property var crankImage: "hand_crank.svg"
	property real crankX: 100
	property real crankY: 100
	property real crankOpacity: Config._.crankableImage.opacity
	property bool showCrank: true
	property real angle: 0
	property real minimumAngle: -Infinity
	property real maximumAngle: Infinity
	property real ratio: 10
	readonly property real position: Math.max(minimumAngle, Math.min(maximumAngle, angle))
	anchors.fill: parent
	required property var screen

	Image {
		id: image
		asynchronous: true
		cache: false
		scale: Math.hypot(parent.width, parent.height) / (Math.min(sourceSize.width, sourceSize.height) || 1)
		x: (parent.width - sourceSize.width) / 2
		y: (parent.height - sourceSize.height) / 2
		rotation: -root.position
	}

	LazyLoader {
		active: root.showCrank && root.screen != null
		HandCrankWindow {
			screen: root.screen
			margins.left: root.crankX; margins.top: root.crankY
			source: Config.imageUrl(root.crankImage)
			crankOpacity: root.crankOpacity
			value: root.angle
			minimumValue: root.minimumAngle
			maximumValue: root.maximumAngle
			degreesPerUnit: -root.ratio
			onMoved: value => root.angle = value
		}
	}
}
