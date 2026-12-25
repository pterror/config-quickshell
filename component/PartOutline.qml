import QtQuick
import qs

// Shows whether the part of a widget it fills is selected.
Rectangle {
	property var widget: null
	property string part: ""

	anchors.fill: parent
	anchors.margins: -2
	z: 1
	visible: part !== "" && (widget?.selectedParts.includes(part) ?? false)
	color: "transparent"
	radius: Config._.style.rectangle.radius
	border.color: Config._.style.selection.outline
	border.width: 1 / (widget?.contentScale ?? 1)
}
