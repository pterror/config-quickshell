import qs.io
import qs.target

ValueTarget {
	label: qsTr("Wallpaper sideways")
	from: -0.5
	to: 0.5
	value: WallpaperView.of(screen?.name ?? "").x
	stepSize: 0.01
	text: qsTr("%1%").arg(Math.round(value * 100))

	function set(value: real) { WallpaperView.change(screen.name, { x: value }) }
}
