import QtQuick
import QtQuick.Dialogs
import "../library/FileUrls.mjs" as FileUrls

// Opens a dialog that chooses a file, or a folder if `folder` is set.
PanelButton {
	id: root

	property string title: text
	property bool folder: false
	property string startFolder: ""
	// Such as ["Pictures (*.png *.jpg)"].
	property var nameFilters: []
	signal picked(string path)

	text: qsTr("Browse…")
	onClicked: {
		dialog.active = true
		dialog.item.open()
	}

	Loader {
		id: dialog
		active: false
		visible: false
		sourceComponent: root.folder ? folderDialog : fileDialog
	}

	readonly property url _startUrl: startFolder.startsWith("/") ? FileUrls.toUrl(startFolder) : ""

	Component {
		id: folderDialog
		FolderDialog {
			title: root.title
			currentFolder: root._startUrl
			onAccepted: root.picked(FileUrls.toPath(String(selectedFolder)))
		}
	}

	Component {
		id: fileDialog
		FileDialog {
			title: root.title
			nameFilters: root.nameFilters
			currentFolder: root._startUrl
			onAccepted: root.picked(FileUrls.toPath(String(selectedFile)))
		}
	}
}
