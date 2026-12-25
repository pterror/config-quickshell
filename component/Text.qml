import QtQuick as Q
import QtQuick.Layouts
import qs

Q.Text {
	id: root
	property var theme: Config._.style
	Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
	anchors.margins: Config._.style.hBar.margins
	font.family: Config._.font.family
	font.pointSize: root.theme.widget.fontSize
	color: root.theme.widget.fg
}
