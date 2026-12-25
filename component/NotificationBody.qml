import QtQuick
import qs.component
import "../library/NotificationText.mjs" as NotificationText

// Draws a notification's body. Its markup can't load anything, and links open on a click.
Text {
	required property string body

	text: NotificationText.toStyledText(body)
	textFormat: Text.StyledText
	wrapMode: Text.Wrap
	elide: Text.ElideRight
	linkColor: color
	onLinkActivated: link => {
		if (NotificationText.isSafeLink(link)) Qt.openUrlExternally(link)
	}

	HoverHandler {
		enabled: parent.hoveredLink !== ""
		cursorShape: Qt.PointingHandCursor
	}
}
