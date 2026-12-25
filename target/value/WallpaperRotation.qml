import qs
import qs.io
import qs.target

ValueTarget {
	label: qsTr("Wallpaper rotation")
	from: Config._.crankableImage.minimumAngle ?? -Infinity
	to: Config._.crankableImage.maximumAngle ?? Infinity
	value: WallpaperView.of(screen?.name ?? "").rotation
	// A crank turns ten times as far as the picture.
	stepSize: 1.5
	text: qsTr("%1°").arg(Math.round(value))

	function set(value: real) { WallpaperView.change(screen.name, { rotation: value }) }
}
