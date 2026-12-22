pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "root:/library/Units.mjs" as Units

Singleton {
	property string interface_: Config.services.network.interface_ || Config._.network.interface_
	property string sampledInterface: ""
	property bool haveSample: false
	property real upload: 0
	property real download: 0
	property real uploadSec: 0
	property real downloadSec: 0
	readonly property var uploadRate: Units.byteDisplayParts(uploadSec)
	readonly property var downloadRate: Units.byteDisplayParts(downloadSec)
	property string uploadSecText: uploadRate.amount + uploadRate.suffix
	property string downloadSecText: downloadRate.amount + downloadRate.suffix

	function sampleInterface(text) {
		if (!text || !interface_)
			return null
		const escaped = interface_.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
		const match = text.match(new RegExp("^\\s*" + escaped + ":\\s*(.+)$", "m"))
		if (!match)
			return null
		const fields = match[1].trim().split(/\s+/)
		if (fields.length < 16)
			return null
		return {
			download: Number(fields[0]) || 0,
			upload: Number(fields[8]) || 0
		}
	}

	Timer {
		interval: 1000; running: true; repeat: true; triggeredOnStart: true
		onTriggered: {
			file.reload()
			const sample = sampleInterface(file.text())
			const comparable = haveSample && sampledInterface === interface_ && sample !== null
			uploadSec = comparable ? Math.max(0, sample.upload - upload) : 0
			downloadSec = comparable ? Math.max(0, sample.download - download) : 0
			haveSample = sample !== null
			sampledInterface = interface_
			if (sample) {
				upload = sample.upload
				download = sample.download
			}
		}
	}

	FileView { id: file; path: "/proc/net/dev" }
}
