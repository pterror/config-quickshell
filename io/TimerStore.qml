pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Timer and stopwatch state, keyed by widget instance ID and saved to data/timers.json.
// Only timestamps and durations are stored (epoch ms and ms), so readers derive elapsed
// and remaining time and nothing is written while a clock runs.
//
// timer:     durationMs   the duration the user last set
//            endsAt       when it runs out, or 0 while idle or paused; stays set once finished
//            remainingMs  time left while paused, otherwise null
//            alerted      DueAlerts has dealt with this run
// stopwatch: startedAt    when it was last started, or 0 while stopped
//            accumulatedMs  time from earlier runs
//            laps         elapsed ms at each lap, newest first
Singleton {
	id: root

	readonly property var _newTimer: ({ durationMs: 5 * 60 * 1000, endsAt: 0, remainingMs: null, alerted: false })
	readonly property var _newStopwatch: ({ startedAt: 0, accumulatedMs: 0, laps: [] })

	// Runs DueAlerts still has to deal with, including ones that haven't ended yet.
	readonly property var unalertedTimers: Object.keys(adapter.timers)
		.map(id => Object.assign({ id }, timer(id)))
		.filter(timer => timer.endsAt > 0 && !timer.alerted && Config.widgetInstance(timer.id))

	function timer(id: string): var {
		return Object.assign({}, _newTimer, adapter.timers[id])
	}

	function timerRemainingMs(timer: var, now: real): real {
		if (timer.alerted) return 0
		return timer.endsAt > 0 ? Math.max(0, timer.endsAt - now) : timer.remainingMs ?? timer.durationMs
	}

	function setTimerDuration(id: string, durationMs: real) {
		if (timer(id).endsAt > Date.now()) return
		_updateTimer(id, { durationMs, endsAt: 0, remainingMs: null, alerted: false })
	}

	function startTimer(id: string) {
		const current = timer(id)
		const remainingMs = current.remainingMs ?? current.durationMs
		if (current.endsAt > Date.now() || remainingMs <= 0) return
		_updateTimer(id, { endsAt: Date.now() + remainingMs, remainingMs: null, alerted: false })
	}

	function pauseTimer(id: string) {
		const remainingMs = timer(id).endsAt - Date.now()
		if (remainingMs > 0) _updateTimer(id, { endsAt: 0, remainingMs })
	}

	function resetTimer(id: string) {
		_updateTimer(id, { endsAt: 0, remainingMs: null, alerted: false })
	}

	function markTimerAlerted(id: string) {
		_updateTimer(id, { alerted: true })
	}

	// "MM:SS", or "HH:MM:SS" from an hour up. Rounds up, so 0 only shows once time is up.
	function formatDuration(ms: real): string {
		const total = Math.max(0, Math.ceil(ms / 1000))
		const parts = [Math.floor(total / 60) % 60, total % 60]
		if (total >= 3600) parts.unshift(Math.floor(total / 3600))
		return parts.map(part => String(part).padStart(2, "0")).join(":")
	}

	function stopwatch(id: string): var {
		return Object.assign({}, _newStopwatch, adapter.stopwatches[id])
	}

	function stopwatchElapsedMs(stopwatch: var, now: real): real {
		return stopwatch.accumulatedMs + (stopwatch.startedAt > 0 ? Math.max(0, now - stopwatch.startedAt) : 0)
	}

	function startStopwatch(id: string) {
		if (stopwatch(id).startedAt === 0) _updateStopwatch(id, { startedAt: Date.now() })
	}

	function stopStopwatch(id: string) {
		_updateStopwatch(id, { startedAt: 0, accumulatedMs: stopwatchElapsedMs(stopwatch(id), Date.now()) })
	}

	function lapStopwatch(id: string) {
		const current = stopwatch(id)
		if (current.startedAt === 0) return
		_updateStopwatch(id, { laps: [stopwatchElapsedMs(current, Date.now())].concat(current.laps) })
	}

	function resetStopwatch(id: string) {
		_updateStopwatch(id, _newStopwatch)
	}

	// A widget's timer and stopwatch state, for `restore` to bring back after it was removed.
	function snapshot(id: string): var {
		return { timer: adapter.timers[id], stopwatch: adapter.stopwatches[id] }
	}

	// Keeps the other removed widgets' state, since those may be restored next.
	function restore(id: string, state: var) {
		if (state?.timer) adapter.timers = Object.assign({}, adapter.timers, { [id]: state.timer })
		if (state?.stopwatch) adapter.stopwatches = Object.assign({}, adapter.stopwatches, { [id]: state.stopwatch })
		if (state?.timer || state?.stopwatch) file.writeAdapter()
	}

	function _updateTimer(id: string, patch: var) {
		adapter.timers = _updated(adapter.timers, id, patch)
		file.writeAdapter()
	}

	function _updateStopwatch(id: string, patch: var) {
		adapter.stopwatches = _updated(adapter.stopwatches, id, patch)
		file.writeAdapter()
	}

	// Also drops the state of widgets that have been removed.
	function _updated(entries: var, id: string, patch: var): var {
		const next = {}
		for (const key of Object.keys(entries))
			if (Config.widgetInstance(key)) next[key] = entries[key]
		next[id] = Object.assign({}, entries[id], patch)
		return next
	}

	FileView {
		id: file
		path: Config.url("data/timers.json")
		// A write before the first load would replace the saved state.
		blockLoading: true
		// A reload can follow at any moment and has to read the latest state.
		blockWrites: true
		printErrors: false

		JsonAdapter {
			id: adapter
			property var timers: ({})
			property var stopwatches: ({})
		}
	}
}
