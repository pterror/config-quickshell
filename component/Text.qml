import QtQuick as Q
import QtQuick.Layouts
import qs

Q.Text {
	id: root
	property var theme: Config._.style

	// Use uiText for shell labels and text for literal content.
	property string uiText: ""
	property bool styleLabel: true
	text: styleLabel && uiText ? Config.speak(uiText) : uiText

	Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
	anchors.margins: Config._.style.hBar.margins
	font.family: Config._.font.family
	font.pointSize: root.theme.widget.fontSize
	color: root.theme.widget.fg
}
