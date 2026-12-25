pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs
import "../library/NotificationText.mjs" as NotificationText

// The desktop's notification server. It starts when something first uses this singleton, which
// only the desktop shell should do. While another server owns the name, Quickshell waits for it
// to leave and nothing arrives here.
//
// A notification lives until it is dismissed, its app closes it, or its time runs out. Every one
// that isn't transient is also kept in `entries`, saved to data/notifications.json, newest first:
//
// id              unique, in epoch ms
// notificationId  its ID on the bus, only meaningful while this process runs
// time            when it arrived or was last replaced, in epoch ms
// app             its name, or "" if it was unknown at the time, so show it with nameOf()
// summary         plain text on a single line
// unread          whether the user has neither dismissed it nor opened the history since
// body            may hold markup, so draw it with NotificationBody
// appIcon, desktopEntry  as the app sent them, for iconOf()
// image           URL of its picture, or "" if it was sent as pixels, which aren't kept
Singleton {
	id: root

	// Live notifications to show, from the top. While `held`, new ones join at the end, so that
	// nothing moves under the pointer.
	readonly property var popups: _trackers
		.filter(tracker => !doNotDisturb || tracker.critical)
		.map(tracker => tracker.notification)
	// Set while the user is busy with the popups. None of them run out of time.
	property bool held: false

	readonly property bool doNotDisturb: Config._.notifications.doNotDisturb
	readonly property var entries: adapter.entries
	readonly property int unreadCount: entries.filter(entry => entry.unread).length

	// Beyond this many the oldest live notification expires, critical ones last.
	readonly property int _liveLimit: 100
	property list<var> _trackers: []
	property real _lastEntryId: 0

	function setDoNotDisturb(on: bool) {
		Config.set("notifications.doNotDisturb", on)
	}

	function defaultAction(notification: Notification): NotificationAction {
		return Array.from(notification.actions).find(action => action.identifier === "default") ?? null
	}

	function dismissPopups() {
		popups.forEach(notification => notification.dismiss())
	}

	// Clearing something from the history also dismisses it if it is still live.
	function removeEntry(id: real) { _removeEntries(entry => entry.id === id) }
	function removeApp(app: string) { _removeEntries(entry => nameOf(entry) === app) }
	function removeAll() { _removeEntries(() => true) }

	function markAllRead() { _markRead(() => true) }

	// The app's name. Takes a notification or an entry.
	function nameOf(source: var): string {
		return NotificationText.singleLine(source.app ?? source.appName, 80)
			|| (_desktopEntry(source.desktopEntry)?.name ?? "") || qsTr("Unknown app")
	}

	// The apps are still being read for a moment after the shell starts, so a binding on this has to
	// depend on them.
	function _desktopEntry(id: string): var {
		return DesktopEntries.applications.values.length && id ? DesktopEntries.byId(id) : null
	}

	function summaryOf(notification: Notification): string {
		return NotificationText.singleLine(notification.summary, 200)
	}

	function bodyOf(notification: Notification): string {
		return NotificationText.limitBody(notification.body, 2000)
	}

	// The URL of an app's icon, or "". Takes a notification or an entry.
	function iconOf(source: var): string {
		const desktopEntry = source.desktopEntry
			? _desktopEntry(source.desktopEntry) : DesktopEntries.heuristicLookup(source.app ?? source.appName)
		return _iconUrl(source.appIcon) || _iconUrl(desktopEntry?.icon ?? "")
	}

	// The URL of the picture sent with a notification, or "".
	function imageOf(notification: Notification): string {
		const image = notification.image
		// Quickshell puts whatever the app named behind image://icon/, even if it doesn't exist.
		return image.startsWith("image://qsimage/") ? image : _iconUrl(image.replace("image://icon/", ""))
	}

	function _iconUrl(icon: string): string {
		return icon && (NotificationText.localFile(icon) || Quickshell.iconPath(icon, true))
	}

	function _markRead(matches: var) {
		if (!adapter.entries.some(entry => entry.unread && matches(entry))) return
		adapter.entries = adapter.entries.map(entry => entry.unread && matches(entry) ? Object.assign({}, entry, { unread: false }) : entry)
		_save()
	}

	function _removeEntries(matches: var) {
		const removed = adapter.entries.filter(matches).map(entry => entry.id)
		adapter.entries = adapter.entries.filter(entry => !removed.includes(entry.id))
		_save()
		_trackers.filter(tracker => removed.includes(tracker.entryId)).forEach(tracker => tracker.notification.dismiss())
	}

	function _track(notification: Notification) {
		const tracker = trackerComponent.createObject(root, { notification })
		const next = _trackers.slice()
		const leadingCritical = next.findIndex(tracker => !tracker.critical)
		next.splice(held || leadingCritical < 0 ? next.length : tracker.critical ? 0 : leadingCritical, 0, tracker)
		_trackers = next

		if (next.length <= _liveLimit) return
		const expendable = next.filter(tracker => !tracker.critical)
		;(expendable.length ? expendable : next)
			.reduce((oldest, tracker) => tracker.notification.id < oldest.notification.id ? tracker : oldest)
			.notification.expire()
	}

	// Adds the tracked notification to the history, or updates its entry.
	function _record(tracker: var) {
		const notification = tracker.notification
		if (notification.transient) return
		if (!tracker.entryId) tracker.entryId = _lastEntryId = Math.max(Date.now(), _lastEntryId + 1)
		const image = imageOf(notification)
		const entry = {
			id: tracker.entryId,
			notificationId: notification.id,
			time: Date.now(),
			app: NotificationText.singleLine(notification.appName, 80),
			unread: true,
			summary: summaryOf(notification),
			body: bodyOf(notification),
			appIcon: _short(notification.appIcon),
			desktopEntry: _short(notification.desktopEntry),
			image: image.startsWith("image://qsimage/") ? "" : _short(image),
		}
		adapter.entries = [entry].concat(adapter.entries.filter(other => other.id !== entry.id))
			.slice(0, Math.max(0, Config._.notifications.historyLimit))
		_save()
	}

	// A path or name that is too long is no use when shortened.
	function _short(text: string): string {
		return text.length <= 1000 ? text : ""
	}

	// Writes at most once a second, since an app can replace a notification many times a second.
	function _save() {
		if (saveCooldown.running) {
			saveCooldown.pending = true
			return
		}
		file.writeAdapter()
		saveCooldown.start()
	}

	Timer {
		id: saveCooldown
		property bool pending: false
		interval: 1000
		onTriggered: {
			if (!pending) return
			pending = false
			root._save()
		}
	}

	NotificationServer {
		bodyMarkupSupported: true
		bodyHyperlinksSupported: true
		actionsSupported: true
		imageSupported: true
		inlineReplySupported: true
		// Replacing a notification changes it without emitting this again. After a config reload
		// it is emitted for each one that is still live.
		onNotification: notification => {
			notification.tracked = true
			root._track(notification)
		}
	}

	Component {
		id: trackerComponent

		Scope {
			id: tracker
			required property Notification notification
			property real entryId: 0
			readonly property bool critical: notification.urgency === NotificationUrgency.Critical
			// 0 if it stays until it is dismissed. Quickshell documents expireTimeout as seconds,
			// but 0.3.2 passes on the milliseconds that the app sent.
			readonly property real timeoutMs: critical ? 0
				: notification.expireTimeout < 0 ? Config._.notifications.popupDuration : notification.expireTimeout

			Component.onCompleted: {
				// After a reload, the entry from before it is still the right one.
				const known = notification.lastGeneration
					? root.entries.find(entry => entry.notificationId === notification.id) : null
				if (known) entryId = known.id
				else root._record(tracker)
			}

			Timer {
				id: expiry
				interval: Math.max(1, tracker.timeoutMs)
				running: tracker.timeoutMs > 0 && !root.held
				onTriggered: tracker.notification.expire()
			}

			// A replacement changes several properties in a row.
			Timer {
				id: replaced
				interval: 0
				onTriggered: {
					root._record(tracker)
					if (expiry.running) expiry.restart()
				}
			}

			Connections {
				target: tracker.notification
				function onAppNameChanged() { replaced.start() }
				function onAppIconChanged() { replaced.start() }
				function onSummaryChanged() { replaced.start() }
				function onBodyChanged() { replaced.start() }
				function onUrgencyChanged() { replaced.start() }
				function onActionsChanged() { replaced.start() }
				function onHintsChanged() { replaced.start() }
				function onImageChanged() { replaced.start() }
				function onClosed(reason) {
					if (reason === NotificationCloseReason.Dismissed) root._markRead(entry => entry.id === tracker.entryId)
					root._trackers = root._trackers.filter(other => other !== tracker)
					tracker.destroy()
				}
			}
		}
	}

	FileView {
		id: file
		path: Config.url("data/notifications.json")
		// A write before the first load would replace the saved history.
		blockLoading: true
		// A reload can follow at any moment and has to read the latest history.
		blockWrites: true
		printErrors: false

		JsonAdapter {
			id: adapter
			property var entries: []
		}
	}
}
