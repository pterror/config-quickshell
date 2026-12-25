# Adding a control

A control is a component that someone can use in place of a standard one: a crank or an air pump for a slider, a game for a button, a morse key for a text field. It has the interface of the Qt Quick control it stands in for. It doesn't know what it drives, and what it drives doesn't know which control it is.

## Pick the interface

| It sets | Folder | Interface | Base |
| --- | --- | --- | --- |
| a value | `control/value/` | a [Slider](https://doc.qt.io/qt-6/qml-qtquick-controls-slider.html): `from`, `to`, `value`, `stepSize`, `pressed`, `moved()`, `increase()`, `decrease()` | `ValueControl` |
| something off | `control/button/` | a [Button](https://doc.qt.io/qt-6/qml-qtquick-controls-button.html): `text`, `clicked()` when it is won, `canceled()` when it is lost | `ActionControl` |
| a text | `control/text/` | a [TextField](https://doc.qt.io/qt-6/qml-qtquick-controls-textfield.html): `text`, `textEdited()`, `accepted()` | `LauncherField`, or a `TextField` from `QtQuick.Templates` |

The bases are in `component/`. Put the control in one file in its folder. The file's name is what the configuration calls it. There is nothing to register.

```qml
// control/value/Knob.qml
import QtQuick
import qs
import qs.component

ValueControl {
	id: root
	// Three quarters of a turn for the whole range. One without ends goes by steps.
	readonly property real degreesPerUnit: Number.isFinite(to - from) ? 270 / (to - from) : 15 / (stepSize || 1)
	implicitWidth: 80
	implicitHeight: 80

	Rectangle {
		anchors.fill: parent
		radius: width / 2
		color: Config._.style.widget.bg
		border.color: root.visualFocus ? Config._.style.glass.borderHover : Config._.style.widget.outline
		rotation: root.value * root.degreesPerUnit

		Rectangle {
			anchors.horizontalCenter: parent.horizontalCenter
			width: 4
			height: parent.height / 3
			color: Config._.style.widget.accent
		}
	}

	TurnArea {
		anchors.fill: parent
		onPressedChanged: root.pressed = pressed
		onTurned: degrees => root.moveTo(root.value + degrees / root.degreesPerUnit)
	}
}
```

```qml
// control/button/ThreeTaps.qml
import QtQuick
import qs.component

ActionControl {
	id: root
	property int taps: 0
	implicitWidth: 120
	implicitHeight: 60

	function tap() {
		giveUp.restart()
		if (++taps < 3) return
		reset()
		clicked()
	}
	function reset() { giveUp.stop(); taps = 0 }

	Keys.onSpacePressed: tap()
	Text { anchors.centerIn: parent; text: `${root.text} ${root.taps}/3` }
	TapHandler { onTapped: root.tap() }
	Timer { id: giveUp; interval: 1000; onTriggered: { root.reset(); root.canceled() } }
}
```

## Try it

Search for “controls” in the launcher, run `qs ipc call desktop openControls`, or run the page without the shell:

```sh
qs -p ~/.config/quickshell/controls.qml
```

The page shows every control with its value and what it reports, and drives nothing. **Reset** changes the value from outside, which the control has to follow, also after it has been used. Try the ranges at the top too. A control that doesn't load is replaced by the plain one, and the log says why.

A new file shows up right away, but Quickshell only watches it for changes from the next reload on. To see your edits to it, first save a change to any other file, such as a new line in `shell.qml`, or restart the page.

## What every control has to do

- **Change its own value with `moveTo()`.** Assigning `value` in QML removes the binding of whoever uses the control, and it stops following what it controls. `moveTo()` also keeps to the range and reports `moved()`. A text field can use `insert()`, `remove()`, and `clear()`, and then has to call `textEdited()` itself.
- **Take any range.** `from` and `to` can be negative, tiny, or infinite, as for the wallpaper's rotation. `position` means nothing if one of them is infinite, so move by steps then. `stepSize` is a comfortable small change, or 0 if there is none.
- **Follow `value` while nobody is using it**, and set `pressed` while somebody is.
- **Work with the keyboard** where that makes sense. `ValueControl` comes with the arrow keys and the wheel. Show `visualFocus`.
- **Respect `Config._.reducedMotion`.** Skip decorative movement, and settle at once where something would swing. `Spring` does that itself.
- **Do nothing while hidden.** Run animations and timers only while `shown` and while something moves. A text control has to work it out: `visible && Window.window?.visible`.
- **Have an implicit size**, and draw properly at any other. Sizes come from the configuration too.
- **Take colors from `Config._.style`**, and text sizes and fonts too.
- **Don't depend on the frame rate.** Multiply speeds by `frameTime`.

Optional properties can be set from the configuration, so give the ones that people may want to change good defaults.

Shared pieces in `component/`: `TurnArea` turns dragging around a point into rotation, `MomentumAnimation` keeps something moving after a flick, and `Spring` swings something back to rest.

If a file newly gets an inline `component X:`, Quickshell can't reload it while the shell runs. Put such a part in a file of its own, outside `control/`, where every file counts as a control.

## Choosing a control

These settings take a name from the matching folder. An empty name, or one that doesn't load, gives the plain control.

- `controls.volume` and `controls.microphone`: the volume controls in the bar and in widgets. They are also in the settings window.
- `crankableImage.control`: what turns the picture when the wallpaper is one you turn with a crank.
- The **Control** widget, for which you choose the control and what it does in the widget's settings.
- `controls.desktop`: any number of controls on the desktop, below the windows. Each screen gets its own, and those for the wallpaper change that screen's.

```json
{
  "controls": {
    "desktop": [
      { "control": "HandCrank", "drives": "WallpaperRotation", "x": 16, "y": 48 },
      { "control": "HandCrank", "drives": "WallpaperZoom", "x": 16, "y": 180 },
      { "control": "HandCrank", "drives": "WallpaperX", "x": 16, "y": 312 },
      { "control": "HandCrank", "drives": "WallpaperY", "x": 16, "y": 444, "opacity": 0.5 },
      { "control": "Button", "drives": "ResetWallpaper", "x": 16, "y": 576, "screen": "HDMI-A-1" }
    ]
  }
}
```

An entry can also have `width`, `height`, and `properties`, which are set on the control, such as `{ "degreesPerUnit": 90 }`.

To use a chosen control somewhere new, put a `ValueInput`, `ButtonInput`, or `TextFieldInput` where the standard control would go, and bind its `control` to a setting.

## Adding something to drive

Files in `target/value/`, `target/button/`, and `target/text/` are what `drives` can name. Extend `ValueTarget`, `ButtonTarget`, or `TextTarget`, bind `value` or `text` to the current state, and add `set(value)`, `set(text)`, or `trigger()`:

```qml
// target/value/Brightness.qml
import qs.target

ValueTarget {
	label: qsTr("Brightness")
	value: Screens.brightness
	stepSize: 0.05

	function set(value: real) { Screens.brightness = value }
}
```

`screen` is the screen the control is on.
