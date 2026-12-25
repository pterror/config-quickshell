import QtQuick
import qs.io

// Shows the control that the configuration names, or the plain one if there is none or it doesn't
// load. The base of ValueInput, ButtonInput, and TextFieldInput, which are what to use.
Loader {
	id: root

	required property string kind
	// What the control must have to stand in for the plain one.
	required property var members
	required property Component plain
	// A file name in control/<kind>/, without `.qml`. Empty shows the plain control.
	property string control: ""
	// Changes to properties of the chosen control that only it may have, such as a crank's
	// `degreesPerUnit`. They aren't set on the plain one.
	property var properties: ({})
	// What it is for, to someone who can't see where it is.
	property string label: ""
	// Whether the chosen control didn't load.
	property bool fellBack: false
	// Fires when `item` is a new control, to connect it.
	signal attached()

	property bool _ready: false

	function _load() {
		if (!_ready) return
		fellBack = false
		if (control) {
			const url = Controls.controlUrl(kind, control)
			if (String(url)) setSource(url, properties)
			const missing = item ? members.filter(name => item[name] === undefined) : []
			if (item && !missing.length) {
				_attach()
				return
			}
			console.warn(`Using the plain control instead of ${control} from control/${kind}/`,
				missing.length ? `because it has no ${missing.join(", ")}` : "because it didn't load")
			fellBack = true
		}
		setSource("")
		sourceComponent = plain
		_attach()
	}

	function _attach() {
		// The loader is a focus scope, and passes the keyboard on to this.
		item.focus = true
		_name()
		attached()
	}

	function _name() { if (item && label) item.Accessible.name = label }

	onLabelChanged: _name()
	onControlChanged: _load()
	onPlainChanged: if (!control || fellBack) _load()
	onPropertiesChanged: if (control) _load()
	Component.onCompleted: {
		_ready = true
		_load()
	}
}
