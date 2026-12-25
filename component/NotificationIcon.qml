import QtQuick
import QtQuick.Layouts

// A picture or icon that a notification refers to. Takes up no room if it can't be loaded.
Image {
	property int size: 32

	visible: status === Image.Ready
	width: size
	height: size
	// A layout would go by the picture's own size, which is all that one sent as pixels comes in.
	Layout.preferredWidth: size
	Layout.preferredHeight: size
	sourceSize: Qt.size(size * Screen.devicePixelRatio, size * Screen.devicePixelRatio)
	fillMode: Image.PreserveAspectFit
	asynchronous: true
	// Apps reuse a file name for another picture.
	cache: false
}
