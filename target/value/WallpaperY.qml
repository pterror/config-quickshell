import qs.io
import qs.target

ValueTarget {
	label: qsTr("Wallpaper up and down")
	from: -0.5
	to: 0.5
	value: WallpaperView.of(screen?.name ?? "").y
	stepSize: 0.01
	text: qsTr("%1%").arg(Math.round(value * 100))

	function set(value: real) { WallpaperView.change(screen.name, { y: value }) }
}
