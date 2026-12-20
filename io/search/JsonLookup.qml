import QtQuick

QtObject {
	id: root

	property string url: ""
	property var headers: ({})
	property var data: null
	property bool failed: false
	property var request: null

	property Timer debounce: Timer {
		interval: 400
		onTriggered: root.fetch()
	}

	property Timer timeout: Timer {
		interval: 12000
		onTriggered: {
			root.failed = true
			root.cancel()
		}
	}

	onUrlChanged: restart()
	onHeadersChanged: restart()
	Component.onDestruction: cancel()

	function cancel() {
		debounce.stop()
		timeout.stop()
		const active = request
		request = null
		active?.abort()
	}

	function restart() {
		cancel()
		data = null
		failed = false
		if (url) debounce.restart()
	}

	function fetch() {
		const xhr = new XMLHttpRequest()
		request = xhr
		xhr.onreadystatechange = () => {
			if (request !== xhr || xhr.readyState !== XMLHttpRequest.DONE) return
			timeout.stop()
			request = null
			try {
				data = xhr.status === 200 ? JSON.parse(xhr.responseText) : null
			} catch (error) {
				data = null
			}
			failed = !data
		}
		xhr.open("GET", url)
		for (const name of Object.keys(headers)) xhr.setRequestHeader(name, headers[name])
		timeout.restart()
		xhr.send()
	}
}
