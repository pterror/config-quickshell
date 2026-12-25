import QtQuick
import qs
import qs.component as UI

// Text whose size and color can be changed by pointing at it while its widget is being edited.
// Texts with the same part name share them. Any other item in a widget becomes a part by
// declaring the same `widgetPart`, `defaultSize` and `defaultColor`.
UI.Text {
	id: root
	property var widget: null
	property string widgetPart: ""
	property real defaultSize: widget?.configuredTextSize() ?? Config._.style.widget.fontSize
	property color defaultColor: Config._.style.widget.fg

	color: widget?.partColor(widgetPart, defaultColor) ?? defaultColor
	font.pointSize: Math.max(1, widget?.partSize(widgetPart, defaultSize) ?? defaultSize)

	PartOutline {
		widget: root.widget
		part: root.widgetPart
	}
}
