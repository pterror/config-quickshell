import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.component
import qs.io
import qs.widget
import qs

// What one monitor shows while the session is locked.
//
// `lock.input` in the configuration can name a QML file to use in place of the password field, a
// toy. It stands in for a standard input:
//   text field  `text` and accepted(). The text is checked as the password.
//   button      clicked() when a game is won, and canceled() when it is lost. `lock.win` says what
//               winning does.
// It is centered where the password field would be, unless its root is anchored to its parent, which
// covers the whole screen. If it declares a property `lock`, that is set to the AuthContext, where it
// can read `failures`, `failed`, and `checking`.
//
// The password works whatever the toy does, so a toy never holds the keyboard. This screen does. It
// takes down what is typed and passes the keys on to the item in the toy that would have the focus.
// If the toy doesn't answer Enter, what was typed is checked as the password.
Item {
	id: root

	required property AuthContext context

	property Item toy: null
	// The item in the toy that the keys go to.
	property Item toyFocus: null
	property string toyError: ""
	// The toy answered the key that is being handled.
	property bool _answered: false
	property int _focusFights: 0

	readonly property var theme: Config._.style
	readonly property bool typing: context.passwordShown || context.asking || !toy
	readonly property Item keyHolder: typing ? field : catcher
	readonly property Item focused: Window.activeFocusItem

	function holdKeys() {
		if (root.focused !== root.keyHolder) root.keyHolder.forceActiveFocus()
	}

	function loadToy() {
		const path = Config._.lock.input
		if (!path || !context.toysAllowed) return
		const component = Qt.createComponent(path.startsWith("file:") || path.startsWith("/") ? Qt.resolvedUrl(path) : Config.url(path))
		const item = component.status === Component.Ready ? component.createObject(stage) : null
		if (!(item instanceof Item) || (!item.accepted && !item.clicked)) {
			console.warn(`Can't unlock with ${path}: ${component.errorString() || "it has neither accepted() nor clicked()"}`)
			item?.destroy()
			toyError = qsTr("%1 didn't load.").arg(path.split("/").pop())
			return
		}
		if (!item.anchors.fill && !item.anchors.centerIn) {
			item.x = Qt.binding(() => content.x + slot.x + (slot.width - item.width) / 2)
			item.y = Qt.binding(() => content.y + slot.y + (slot.height - item.height) / 2)
		}
		if (item.lock !== undefined) item.lock = context
		if (item.accepted) item.accepted.connect(() => {
			if (root.typing || !item.text) return
			root._answered = true
			context.entry = item.text
			item.text = ""
			context.submit()
		})
		else {
			item.clicked.connect(() => {
				root._answered = true
				context.win()
			})
			if (item.canceled) item.canceled.connect(() => {
				root._answered = true
				context.entry = ""
				context.lose()
			})
		}
		toy = item
		findToyFocus()
	}

	function dropToy(reason: string) {
		console.warn(`Stopped using ${Config._.lock.input} to unlock: ${reason}`)
		toyError = qsTr("%1 stopped working.").arg(Config._.lock.input.split("/").pop())
		toy.destroy()
		toy = null
	}

	// Follows `focus` down through the toy, as the window would.
	function findToyFocus() {
		let item = toy
		while (item) {
			const next = Array.from(item.children).find(child => child.focus)
			if (!next) break
			item = next
		}
		toyFocus = item
	}

	function submitTyped() {
		if (!_answered && !typing) context.submit()
		_answered = false
	}

	function goBack() {
		if (context.checking) {
			if (context.slow) context.cancel()
		} else if (context.asking) context.cancel()
		else if (context.entry) context.entry = ""
		else if (context.passwordShown && toy) context.showToy()
		else context.showPassword()
	}

	Component.onCompleted: {
		loadToy()
		holdKeys()
		KeyboardState.refresh()
	}

	onKeyHolderChanged: Qt.callLater(holdKeys)
	onFocusedChanged: {
		if (!focused || focused === keyHolder) return
		if (toy) Qt.callLater(findToyFocus)
		if (++_focusFights > 20 && toy) dropToy("it keeps taking the keyboard")
		Qt.callLater(holdKeys)
	}

	Timer {
		running: root._focusFights > 0
		interval: 1000
		onTriggered: root._focusFights = 0
	}

	WallpaperRandomizer { id: wallpapers }

	Rectangle {
		anchors.fill: parent
		color: "#0b1013"
	}

	Wallpaper {
		source: wallpapers.wallpapers[root.Screen.name] ?? Config.imageUrl("dark_pixel.png")
		opacity: 0.35
	}

	FocusScope {
		id: stage
		anchors.fill: parent
		visible: !root.typing
	}

	Item {
		id: catcher
		Keys.forwardTo: root.toyFocus ? [recorder, root.toyFocus] : [recorder]
	}

	Item {
		id: recorder
		Keys.onPressed: event => {
			KeyboardState.observe(event)
			event.accepted = false
			if (event.key === Qt.Key_Escape) {
				event.accepted = true
				if (!event.isAutoRepeat) root.goBack()
			} else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
				// After the toy has had the key.
				if (!event.isAutoRepeat) Qt.callLater(root.submitTyped)
			} else if (event.key === Qt.Key_Backspace) {
				root.context.entry = event.modifiers & Qt.ControlModifier ? "" : root.context.entry.slice(0, -1)
			} else if (event.text >= " " && event.text !== "\x7f"
				&& !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
				root.context.entry += event.text
			}
		}
	}

	ColumnLayout {
		id: content
		anchors.horizontalCenter: parent.horizontalCenter
		y: Math.max(theme.panel.margins, (root.height - height) * 0.4)
		width: Math.min(parent.width - 2 * theme.panel.margins, 640)
		spacing: theme.panel.margins

		Text {
			text: Config.formatTime(Time.time, Locale.ShortFormat)
			font.pointSize: 64
		}

		Text {
			text: Config.formatDate(Time.time)
			font.pointSize: root.theme.widget.fontSize + 5
		}

		Text {
			Layout.topMargin: root.theme.panel.margins * 3
			text: Quickshell.env("USER") ?? ""
			textFormat: Text.PlainText
			font.pointSize: root.theme.widget.fontSize + 3
		}

		Item {
			id: slot
			Layout.alignment: Qt.AlignHCenter
			implicitWidth: root.typing ? field.width : root.toy.width
			implicitHeight: root.typing ? field.height : root.toy.anchors.fill ? 0 : root.toy.height
			transform: Translate { id: slotShift }

			LauncherField {
				id: field
				width: Math.min(content.width, 320)
				visible: root.typing
				font.pointSize: root.theme.widget.fontSize + 3
				echoMode: root.context.asking && root.context.answerVisible ? TextInput.Normal : TextInput.Password
				inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
				placeholderText: root.context.asking ? root.context.prompt : qsTr("Password")
				Accessible.name: placeholderText
				text: root.context.entry
				onTextEdited: root.context.entry = text
				Keys.onPressed: event => {
					KeyboardState.observe(event)
					event.accepted = true
					if (event.key === Qt.Key_Escape) {
						if (!event.isAutoRepeat) root.goBack()
					} else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
						if (!event.isAutoRepeat) root.context.submit()
					} else if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) event.accepted = false
				}
			}
		}

		// Room for two lines, so that nothing moves when a message appears.
		Text {
			id: status
			Layout.fillWidth: true
			Layout.minimumHeight: 2 * root.theme.widget.fontSize * 2
			horizontalAlignment: Text.AlignHCenter
			wrapMode: Text.Wrap
			textFormat: Text.PlainText
			color: root.context.failed ? root.theme.widget.accent : root.theme.widget.fg
			Accessible.role: Accessible.AlertMessage
			Accessible.name: text
			text: {
				if (root.context.checking) {
					return root.context.slow ? qsTr("Still checking. Press Escape to stop.") : qsTr("Checking…")
				}
				const lines = root.context.message ? [root.context.failed ? "✕ " + root.context.message : root.context.message] : []
				if (root.context.failures > 1 && root.context.failed) lines.push(qsTr("%1 wrong passwords so far.").arg(root.context.failures))
				if (!lines.length && root.toyError) lines.push(root.toyError)
				return lines.join("\n")
			}

			SequentialAnimation {
				id: shake
				loops: 2
				NumberAnimation { target: slotShift; property: "x"; to: 8; duration: 50 }
				NumberAnimation { target: slotShift; property: "x"; to: -8; duration: 100 }
				NumberAnimation { target: slotShift; property: "x"; to: 0; duration: 50 }
			}

			Connections {
				target: root.context
				function onFailuresChanged() { if (root.context.failures && !Config._.reducedMotion) shake.restart() }
			}
		}

		Text {
			visible: KeyboardState.capsLock
			text: qsTr("⇪ Caps lock is on")
		}

		Text {
			visible: !!KeyboardState.layout
			text: KeyboardState.layout
			textFormat: Text.PlainText
			opacity: 0.7
		}

		PanelButton {
			Layout.alignment: Qt.AlignHCenter
			visible: !!root.toy && !root.context.asking
			focusPolicy: Qt.NoFocus
			text: root.typing ? qsTr("Back (Escape)") : qsTr("Type the password (Escape)")
			onClicked: root.typing ? root.context.showToy() : root.context.showPassword()
		}
	}
}
