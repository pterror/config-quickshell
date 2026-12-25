import QtQuick

// Shows a picture or video turned, zoomed, and moved, without uncovering any of this item. Moving
// it past its edge enlarges it by what that takes.
Item {
	id: root

	// The size of the content by itself. It is only shown in these proportions.
	required property size contentSize
	// As WallpaperView has it.
	property var view: ({ rotation: 0, zoom: 1, x: 0, y: 0 })
	// Keeps the content the same size at every angle, where it otherwise grows just enough.
	property bool steady: false
	default property alias content: frame.data

	readonly property real _scale: {
		if (!(contentSize.width > 0 && contentSize.height > 0)) return 0
		const angle = view.rotation * Math.PI / 180
		const cos = Math.cos(angle)
		const sin = Math.sin(angle)
		// Half of what the content has to cover, along its own axes, and how far it is moved.
		const across = (width * Math.abs(cos) + height * Math.abs(sin)) / 2
		const down = (width * Math.abs(sin) + height * Math.abs(cos)) / 2
		const movedX = view.x * width
		const movedY = view.y * height
		const fit = (across, down) => 2 * Math.max(across / contentSize.width, down / contentSize.height)
		const base = steady ? Math.hypot(width, height) / Math.min(contentSize.width, contentSize.height) : fit(across, down)
		return Math.max(base * view.zoom,
			fit(across + Math.abs(movedX * cos + movedY * sin), down + Math.abs(movedY * cos - movedX * sin)))
	}

	clip: true

	Item {
		id: frame
		width: root._scale ? root.contentSize.width * root._scale : root.width
		height: root._scale ? root.contentSize.height * root._scale : root.height
		x: (root.width - width) / 2 + root.view.x * root.width
		y: (root.height - height) / 2 + root.view.y * root.height
		rotation: root.view.rotation
	}
}
