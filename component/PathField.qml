import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import "../library/FileUrls.mjs" as FileUrls

// A path that can be typed or chosen in a file dialog. It is shown as a plain path even when
// `path` is a file URL.
RowLayout {
	id: root

	property var theme: Config._.style
	property string path
	property bool folder: false
	// Report file URLs instead of plain paths.
	property bool asUrl: false
	// Such as ["Pictures (*.png *.jpg)"].
	property var nameFilters: []
	property string label
	property alias placeholderText: field.placeholderText
	// Whether the field holds text that hasn't been reported through picked().
	readonly property bool dirty: field.text !== shown
	readonly property string shown: FileUrls.toPath(path)
	signal picked(string path)

	spacing: theme.widget.margins

	function commit() { if (dirty) report(field.text.trim()) }

	function report(path: string) {
		if (path.startsWith("~/")) path = Quickshell.env("HOME") + path.slice(1)
		picked(asUrl && path.startsWith("/") ? FileUrls.toUrl(path) : path)
		// Shows the stored path again if the change was refused or made no difference.
		field.text = shown
	}

	onShownChanged: field.text = shown

	LauncherField {
		id: field
		theme: root.theme
		Layout.fillWidth: true
		Layout.minimumWidth: 60
		text: root.shown
		Accessible.name: root.label
		onEditingFinished: root.commit()
	}

	BrowseButton {
		theme: root.theme
		Layout.preferredHeight: field.implicitHeight
		Accessible.name: qsTr("Browse for %1").arg(root.label)
		title: root.label
		folder: root.folder
		nameFilters: root.nameFilters
		startFolder: root.folder ? root.shown : root.shown.replace(/\/[^/]*$/, "")
		onPicked: path => root.report(path)
	}
}
