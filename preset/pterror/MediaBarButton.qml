import QtQuick
import QtQuick.Layouts
import qs.component

HoverItem {
	id: root
	required property Component panel
	property Item activeButton: null
	signal panelRequested(Item button, Component panel)

	Layout.fillHeight: true
	contentMargin: 0
	toolTipBelow: false
	active: activeButton === root
	onClicked: panelRequested(root, panel)
}
