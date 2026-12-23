import QtQuick3D
import qs
import qs.component

Viewer3D {
	readonly property bool modelReady: model.status === Loader3D.Ready
	visible: modelReady
	clearColor: "#a351a4"
	cameraX: 0
	cameraY: 35
	cameraZ: 105
	layer.enabled: Config.wallpapers.effect != null
	layer.effect: Config.wallpapers.effect

	Loader3D {
		id: model
		source: Config.url("models3d/BitterMajesty.qml")
	}
}
