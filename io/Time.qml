pragma Singleton

import QtQuick
import Quickshell

Singleton {
	SystemClock {
		id: clock
		precision: SystemClock.Seconds
		onDateChanged: update()
	}

	property alias rawTime: clock.date
	property alias precision: clock.precision
	// Set by update() instead of a binding: a hot reload stops JavaScript before it destroys
	// singletons, and a binding that the clock triggers in between logs a warning.
	property date time: clock.date
	property real timeDelta: 0
	onTimeDeltaChanged: update()
	property int hour: time.getHours()
	property int minute: time.getMinutes()
	property int second: time.getSeconds()

	function update() { time = new Date(Number(clock.date) + timeDelta) }
}
