import QtQuick
import qs.component

Rectangle {
	id: root
	required property var screen
	property alias source: player.source
	property alias view: frame.view
	property alias muted: player.muted
	property alias capacitySeconds: reserve.capacitySeconds
	property alias power: reserve
	property real chargeSecondsPerTurn: 3
	property real angle: 0
	signal crankMoved(real deltaDegrees)
	color: "black"

	function turnCrank(value: real) {
		const delta = value - angle
		angle = value
		reserve.add(Math.abs(delta) * chargeSecondsPerTurn / 360)
		if (delta !== 0) crankMoved(delta)
	}

	PowerReserve {
		id: reserve
		onPoweredChanged: {
			if (powered) player.play()
			else player.pause()
		}
	}

	WallpaperFrame {
		id: frame
		anchors.fill: parent
		contentSize: Qt.size(player.sourceRect.width, player.sourceRect.height)

		VideoPlayer {
			id: player
			autoPlay: false
			muted: true
			onErrorOccurred: (error, message) => console.warn("Crankable video:", message)
		}
	}

	HandCrankWindow {
		screen: root.screen
		margins.left: 16
		margins.top: 48
		value: root.angle
		onMoved: root.turnCrank(value)
	}
}
