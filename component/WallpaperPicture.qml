import QtQuick

WallpaperFrame {
	property alias source: image.source
	contentSize: image.sourceSize

	Wallpaper { id: image }
}
