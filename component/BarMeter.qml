import QtQuick
import QtQuick.Controls.impl as ControlsImpl
import QtQuick.Layouts
import qs.component
import qs

Item {
	id: root
	property real fraction: 0
	property bool showMeter: true
	property bool animateFill: true
	property bool reservePercentage: true
	property url source
	property real iconRotation: 0
	property bool tintIcon: false
	property color trackColor: "#10e0ffff"
	property color fillColor: "#20e0ffff"
	property int minimumLabelWidth: 0
	property alias color: label.color
	property alias text: label.text
	property alias uiText: label.uiText
	property alias font: label.font

	readonly property int horizontalPadding: Math.ceil(Config._.style.button.margins / 2)
	readonly property int iconSize: source.toString() === "" ? 0 : Config._.style.trayStatus.iconSize
	readonly property real fillFraction: Number.isFinite(fraction) ? Math.max(0, Math.min(1, fraction)) : 0
	readonly property real percentageWidth: {
		if (!reservePercentage)
			return 0
		let width = 0
		for (let percentage = 0; percentage <= 100; ++percentage)
			width = Math.max(width, metrics.advanceWidth(qsTr("%1%").arg(percentage)))
		return width
	}
	readonly property int labelWidth: Math.ceil(Math.max(minimumLabelWidth, percentageWidth, metrics.advanceWidth(label.text)))
	implicitWidth: 2 * horizontalPadding + iconSize + labelWidth + (iconSize && labelWidth ? content.spacing : 0)
	implicitHeight: Math.max(24, content.implicitHeight)

	FontMetrics {
		id: metrics
		font: label.font
	}

	Rectangle {
		visible: root.showMeter
		anchors.fill: parent
		radius: Config._.style.rectangle.radius
		color: root.trackColor

		Rectangle {
			anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
			width: parent.width * root.fillFraction
			radius: parent.radius
			color: root.fillColor

			Behavior on width {
				enabled: root.animateFill && !Config._.reducedMotion
				SmoothedAnimation { duration: 1000; velocity: -1 }
			}
		}
	}

	RowLayout {
		id: content
		anchors {
			left: parent.left
			right: parent.right
			leftMargin: root.horizontalPadding
			rightMargin: root.horizontalPadding
			verticalCenter: parent.verticalCenter
		}
		spacing: root.horizontalPadding

		ControlsImpl.ColorImage {
			visible: root.iconSize > 0
			Layout.preferredWidth: root.iconSize
			Layout.preferredHeight: root.iconSize
			opacity: root.tintIcon ? root.color.a : Config._.iconOpacity
			rotation: root.iconRotation
			source: root.source
			color: root.tintIcon ? Qt.rgba(root.color.r, root.color.g, root.color.b, 1) : "transparent"
		}

		Text {
			id: label
			readonly property rect glyphBounds: metrics.tightBoundingRect(text)
			visible: root.labelWidth > 0
			Layout.fillWidth: true
			Layout.minimumWidth: 0
			horizontalAlignment: Text.AlignHCenter
			elide: Text.ElideRight
			textFormat: Text.PlainText

			// The font bounds are relative to the baseline.
			transform: Translate {
				y: root.height / 2 - content.y - label.y - label.baselineOffset
					- (label.glyphBounds.y + label.glyphBounds.height / 2)
			}
		}
	}
}
