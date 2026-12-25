import qs.io
import qs.target

ValueTarget {
	label: qsTr("Wallpaper zoom")
	from: 1
	to: 8
	value: WallpaperView.of(screen?.name ?? "").zoom
	stepSize: 0.1
	text: qsTr("%1×").arg(value.toFixed(1))

	function set(value: real) { WallpaperView.change(screen.name, { zoom: value }) }
}
