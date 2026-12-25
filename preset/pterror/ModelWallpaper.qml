import QtQuick
import QtQuick3D
import qs
import qs.component
import qs.io

Viewer3D {
	// 1 by day and 0 at night, changing from 6:00 to 8:00 and from 18:00 to 21:00.
	readonly property real daylight: {
		const hour = Time.hour + Time.minute / 60
		const x = Math.max(0, Math.min(1, hour < 12 ? (hour - 6) / 2 : (21 - hour) / 3))
		return x * x * (3 - 2 * x)
	}
	readonly property real brightness: Config._.wallpapers.nightBrightness * (1 - daylight) + daylight
	readonly property color dayColor: "#a351a4"
	readonly property bool modelReady: model.status === Loader3D.Ready
	visible: modelReady
	clearColor: Qt.rgba(dayColor.r * brightness, dayColor.g * brightness, dayColor.b * brightness, 1)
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
