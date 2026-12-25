import QtQuick
import qs.component
import qs.io

WidgetText {
	id: root
	property bool lowercase: false
	property bool showApplication: false
	property string placeholder: ""
	readonly property var active: Compositor.activeToplevel
	readonly property string windowTitle: active?.title ?? Compositor.activeWindow.title
	readonly property string application: active?.wayland?.appId ?? active?.appId ?? active?.lastIpcObject?.class ?? ""
	readonly property string displayTitle: (showApplication && application && application !== windowTitle
		? [windowTitle, application].filter(Boolean).join(" · ") : windowTitle) || placeholder

	text: lowercase ? displayTitle.normalize("NFKC").toLowerCase() : displayTitle
	textFormat: Text.PlainText
	elide: Text.ElideRight
}
