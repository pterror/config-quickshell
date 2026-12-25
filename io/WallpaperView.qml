pragma Singleton

import QtQuick
import Quickshell
import qs

// How each screen's wallpaper is turned, zoomed, and moved, kept in config.json.
Singleton {
	id: root

	readonly property var _defaults: ({ rotation: 0, zoom: 1, x: 0, y: 0 })
	property bool _unsaved: false

	// The view of a screen, by its name:
	//   rotation   degrees clockwise, any number of turns within the limits of `crankableImage`
	//   zoom       1 just covers the screen
	//   x, y       how far it is moved right and down, as a share of the screen's width and height
	function of(screen: string): var {
		const view = Object.assign({}, _defaults, Config._.wallpapers.views[screen])
		const { minimumAngle, maximumAngle } = Config._.crankableImage
		view.rotation = Math.max(minimumAngle ?? -Infinity, Math.min(maximumAngle ?? Infinity, view.rotation))
		return view
	}

	// Changes some of a view, and saves it once it stops changing.
	function change(screen: string, values: var) {
		const views = Object.assign({}, Config._.wallpapers.views)
		const view = Object.assign({}, views[screen], values)
		for (const key of Object.keys(view)) if (view[key] === _defaults[key]) delete view[key]
		if (Object.keys(view).length) views[screen] = view
		else delete views[screen]
		if (!Config.preview("wallpapers.views", views)) return
		_unsaved = true
		save.restart()
	}

	function reset(screen: string) { change(screen, _defaults) }

	function _saveNow() {
		if (!_unsaved) return
		_unsaved = false
		const views = Config._.wallpapers.views
		if (Object.keys(views).length) Config.set("wallpapers.views", views)
		else Config.reset("wallpapers.views")
	}

	Component.onDestruction: _saveNow()

	Timer {
		id: save
		interval: 400
		onTriggered: root._saveNow()
	}
}
