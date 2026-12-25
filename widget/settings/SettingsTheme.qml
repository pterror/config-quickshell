import QtQuick
import qs

// The shell's style, made safe for the window where it is edited. It is opaque, outlines focused
// controls, limits sizes to what fits, and gives way to plain colors when text would be hard to read.
QtObject {
	id: root

	// WCAG AA for body text.
	readonly property real _minimumContrast: 4.5
	// Text is only under the pointer for a moment, and it was readable before.
	readonly property real _minimumHoverContrast: 3
	readonly property var _chosen: _copy(Config._.style)
	readonly property color backdrop: _luminance(_over(_chosen.widget.fg, "#808080")) > 0.18 ? "#14181b" : "#f4f6f7"
	// Whether the chosen colors were replaced.
	readonly property bool plain: !_isReadable(_chosen)
	readonly property var style: _finish(plain ? _plainStyle() : _chosen)
	// Of the window. Only the opacity the user chose for it lets anything show through.
	readonly property color background: Qt.alpha(style.panel.bg, Config._.windows.opacity)

	function _copy(object: QtObject): var {
		const copy = {}
		for (const key of Object.keys(object)) {
			const value = object[key]
			if (key === "objectName" || typeof value === "function") continue
			copy[key] = value instanceof QtObject ? _copy(value) : value
		}
		return copy
	}

	function _over(top: color, bottom: color): color {
		const mix = channel => top[channel] * top.a + bottom[channel] * (1 - top.a)
		return Qt.rgba(mix("r"), mix("g"), mix("b"), 1)
	}

	// Relative luminance of an opaque color, as WCAG defines it.
	function _luminance(color: color): real {
		const linear = value => value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4)
		return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b)
	}

	// The contrast ratio of a color drawn on an opaque background.
	function _contrast(top: color, bottom: color): real {
		const a = _luminance(_over(top, bottom))
		const b = _luminance(bottom)
		return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05)
	}

	function _isReadable(style: var): bool {
		const panel = _over(style.panel.bg, backdrop)
		const reads = (text, fill, minimum) => _contrast(text, _over(fill, panel)) >= minimum
		return reads(style.widget.fg, "transparent", _minimumContrast)
			&& reads(style.widget.fg, style.primaryBg, _minimumContrast)
			&& reads(style.primaryFg, style.primaryBg, _minimumContrast)
			&& reads(style.button.fg, style.button.bg, _minimumContrast)
			&& reads(style.widget.fg, style.widget.hoverBg, _minimumHoverContrast)
			&& reads(style.button.fg, style.button.hoverBg, _minimumHoverContrast)
	}

	function _plainStyle(): var {
		const light = _luminance(backdrop) > 0.18
		const text = light ? "#16191c" : "#f2f4f5"
		const tint = alpha => light ? Qt.rgba(0, 0, 0, alpha) : Qt.rgba(1, 1, 1, alpha)
		const colors = { fg: text, accent: text, outline: tint(0.25), hoverBg: tint(0.2) }
		const style = _copy(Config._.style)
		Object.assign(style, {
			primaryFg: text, secondaryFg: tint(0.5), accentFg: text,
			primaryBg: tint(0.08), primaryHoverBg: tint(0.35), highlightBg: tint(0.15),
		})
		Object.assign(style.widget, colors, { bg: tint(0.08) })
		Object.assign(style.button, colors, { bg: tint(0.08) })
		Object.assign(style.panel, colors, { bg: tint(0.05) })
		style.textSelection.bg = light ? "#9cc4f0" : "#2f5d8c"
		style.glass.borderHover = text
		return style
	}

	function _finish(style: var): var {
		const panel = _over(style.panel.bg, backdrop)
		style.panel.bg = panel
		const clamp = (value, low, high) => Math.max(low, Math.min(high, value))
		style.widget.fontSize = clamp(style.widget.fontSize, 8, 16)
		style.widget.margins = clamp(style.widget.margins, 2, 8)
		style.widget.border = clamp(style.widget.border, 1, 3)
		style.button.margins = clamp(style.button.margins, 2, 8)
		style.panel.margins = clamp(style.panel.margins, 4, 12)
		const visible = (color, minimum) => _contrast(color, panel) >= minimum ? color : style.widget.fg
		style.glass.borderHover = visible(style.glass.borderHover, 3)
		style.accentFg = visible(style.accentFg, _minimumContrast)
		style.secondaryFg = visible(style.secondaryFg, 1.3)
		// Fields and buttons need an edge when their fill doesn't stand out.
		const faint = Qt.rgba(style.widget.fg.r, style.widget.fg.g, style.widget.fg.b, style.widget.fg.a * 0.4)
		const edge = color => _contrast(color, panel) >= 1.15 ? color : faint
		style.widget.outline = edge(style.widget.outline)
		style.panel.outline = edge(style.panel.outline)
		style.button.outline = edge(style.button.outline)
		if (_contrast(style.button.bg, panel) < 1.05) style.button.border = Math.max(1, style.button.border)
		if (_contrast(style.widget.fg, _over(style.textSelection.bg, panel)) < _minimumContrast)
			style.textSelection.bg = style.widget.hoverBg
		// Marks the selected tab.
		if (_contrast(style.button.fg, _over(style.button.accent, panel)) < _minimumContrast)
			style.button.accent = style.button.hoverBg
		return style
	}
}
