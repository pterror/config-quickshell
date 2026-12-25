import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.component

// The controls that `controls.desktop` puts on a screen's desktop, below the windows.
Scope {
	id: root
	required property var screen

	readonly property var _entries: {
		const { enabled, showCrank, control } = Config._.crankableImage
		const crank = enabled && showCrank ? [{ control, drives: "WallpaperRotation", x: 16, y: 48, builtIn: true }] : []
		return crank.concat(Array.from(Config._.controls.desktop)
			.filter(entry => entry?.drives && (!entry.screen || entry.screen === screen.name)))
	}

	Variants {
		model: root._entries

		PanelWindow {
			id: window
			required property var modelData

			screen: root.screen
			color: "transparent"
			exclusionMode: ExclusionMode.Ignore
			WlrLayershell.layer: WlrLayer.Bottom
			// Clicking a control gives it the keyboard. Without a pointer nearby it mustn't ask for it,
			// because Hyprland would hand it over at once and keep it from new windows.
			WlrLayershell.keyboardFocus: hover.hovered || control.Window.active
				? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
			anchors { left: true; top: true }
			margins.left: modelData.x ?? 16
			margins.top: modelData.y ?? 48
			implicitWidth: Math.max(1, modelData.width ?? control.implicitWidth)
			implicitHeight: Math.max(1, modelData.height ?? control.implicitHeight)

			HoverHandler { id: hover }

			DrivenControl {
				id: control
				anchors.fill: parent
				focus: true
				control: window.modelData.control ?? ""
				drives: window.modelData.drives
				properties: window.modelData.properties ?? {}
				screen: root.screen
				opacity: (window.modelData.builtIn ? Config._.crankableImage.opacity : window.modelData.opacity ?? 1)
					* (enabled ? 1 : 0.5)
			}
		}
	}
}
