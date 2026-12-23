import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
	readonly property string seat: Quickshell.env("XDG_SEAT") || "seat0"
	readonly property FileView inputs: FileView {
		path: "/proc/bus/input/devices"
		blockAllReads: true
		printErrors: false
	}
	readonly property FileView deviceFile: FileView {
		preload: false
		blockAllReads: true
		printErrors: false
	}

	function read(path) {
		deviceFile.path = path
		return deviceFile.text()
	}

	function status() {
		inputs.reload()
		let foundEvent = false
		let bluetoothKeyboard = false
		let bluetoothPointer = false
		let fallbackKeyboard = false
		let fallbackPointer = false

		for (const device of inputs.text().split("\n\n")) {
			const handler = device.match(/^H: Handlers=.*\b(event\d+)\b/m)?.[1]
			const path = device.match(/^S: Sysfs=(\/devices\/[^\n]+)$/m)?.[1]
			if (!handler || !path) continue
			foundEvent = true

			// Linux BUS_BLUETOOTH, including BlueZ devices backed by UHID.
			const bluetooth = /^I: Bus=0005\b/m.test(device)
			if (!bluetooth && path.startsWith("/devices/virtual/")) continue
			const number = read("/sys" + path + "/" + handler + "/dev").trim()
			const properties = /^\d+:\d+$/.test(number) ? read("/run/udev/data/c" + number) : ""
			if (!properties) {
				if (bluetooth) return "unavailable"
				continue
			}

			const deviceSeat = properties.match(/^E:ID_SEAT=(.+)$/m)?.[1] || "seat0"
			if (deviceSeat !== seat || /^E:LIBINPUT_IGNORE_DEVICE=1$/m.test(properties)) continue
			const keyboard = /^E:ID_INPUT_KEYBOARD=1$/m.test(properties)
			const pointer = /^E:ID_INPUT_(MOUSE|TOUCHPAD|POINTINGSTICK)=1$/m.test(properties)
			if (bluetooth) {
				bluetoothKeyboard = bluetoothKeyboard || keyboard
				bluetoothPointer = bluetoothPointer || pointer
			} else {
				fallbackKeyboard = fallbackKeyboard || keyboard
				fallbackPointer = fallbackPointer || pointer
			}
		}

		if (!foundEvent) return "unavailable"
		const needsKeyboard = bluetoothKeyboard && !fallbackKeyboard
		const needsPointer = bluetoothPointer && !fallbackPointer
		if (needsKeyboard && needsPointer) return "keyboard+pointer"
		if (needsKeyboard) return "keyboard"
		if (needsPointer) return "pointer"
		return "ready"
	}
}
