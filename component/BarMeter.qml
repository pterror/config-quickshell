import QtQuick
import QtQuick.Layouts
import qs.component
import qs

Item {
	id: root
	property real fraction: 0
	property bool showMeter: true
	property bool reservePercentage: true
	property url source
	property alias text: label.text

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
	readonly property int labelWidth: Math.ceil(Math.max(percentageWidth, metrics.advanceWidth(label.text)))
	implicitWidth: 2 * horizontalPadding + iconSize + labelWidth + (iconSize && labelWidth ? content.spacing : 0)
	implicitHeight: Math.max(24, content.implicitHeight)

	FontMetrics {
		id: metrics
		font: label.font
	}

	Rectangle {
		visible: root.showMeter
		anchors.fill: parent
		anchors.leftMargin: root.horizontalPadding + root.iconSize + (root.iconSize ? content.spacing : 0)
		anchors.rightMargin: root.horizontalPadding
		anchors.topMargin: 4
		anchors.bottomMargin: 4
		radius: Config._.style.rectangle.radius
		color: "#10e0ffff"

		Rectangle {
			anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
			width: parent.width * root.fillFraction
			radius: parent.radius
			color: "#20e0ffff"

			Behavior on width {
				enabled: !Config._.reducedMotion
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

		Image {
			visible: root.iconSize > 0
			Layout.preferredWidth: root.iconSize
			Layout.preferredHeight: root.iconSize
			opacity: Config._.iconOpacity
			source: root.source
		}

		Text {
			id: label
			visible: root.labelWidth > 0
			Layout.fillWidth: true
			Layout.minimumWidth: 0
			horizontalAlignment: Text.AlignHCenter
			elide: Text.ElideRight
			textFormat: Text.PlainText
		}
	}
}
