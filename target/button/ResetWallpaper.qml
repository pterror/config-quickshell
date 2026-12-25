import qs.io
import qs.target

ButtonTarget {
	label: qsTr("Straighten the wallpaper")

	function trigger() { WallpaperView.reset(screen.name) }
}
