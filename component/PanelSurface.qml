import QtQuick
import qs

// A panel nothing shows through, for things that open over others. The theme's panel color is
// a translucent tint, so this lays it over a solid color that its text is readable on.
Rectangle {
	readonly property var theme: Config._.style

	radius: theme.panel.radius
	color: Qt.tint(theme.panel.fg.hslLightness > 0.5 ? "#141b20" : "#f2f6f7", theme.panel.bg)
	border.color: theme.panel.outline
	border.width: theme.widget.border
}
