pragma Singleton

import Quickshell

// Lets any part of the shell open the settings window.
Singleton {
	property bool open: false
	// The section that is showing, as an ID from SettingsCatalog.
	property string section: "general"
	// Fires on every request, before a closed window opens, so that an open one can come forward.
	signal requested()

	function show(section = "") {
		if (section) this.section = section
		requested()
		open = true
	}

	// Closes the window if it is open at any section.
	function toggle(section = "") {
		if (open) open = false
		else show(section)
	}
}
