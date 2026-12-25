import QtQuick
import QtMultimedia
import qs.component
import qs

Rectangle {
	id: root
	property bool muted: false
	property int radius: 128
	property int ticks: 12
	property int tickHeight: 24
	property int tickWidth: 6
	property int tickRadius: 2
	property real angle: animation.value
	property real oldAngle: 0
	property real degreesPerTick: 360 / ticks
	property var animation: MomentumAnimation {
		running: velocity !== 0 || newVelocity !== 0
		processValue: x => (x % 360 + 360) % 360
	}
	implicitWidth: radius * 2
	implicitHeight: radius * 2
	color: "transparent"

	function spin(angleDelta) { animation.impulse(angleDelta) }

	onAngleChanged: {
		if (Math.floor(angle / degreesPerTick) !== Math.floor(oldAngle / degreesPerTick)) {
			playClick()
		}
		oldAngle = angle
	}

	function playClick() {
		if (muted) return
		if (!click.playing) {
			click.loops = 1
			click.play()
		} else {
			click.loops = click.loopsRemaining
		}
	}

	Repeater {
		model: ticks

		Rectangle {
			required property int modelData
			width: root.tickWidth
			height: root.tickHeight
			radius: tickRadius
			color: Config._.style.widget.bg
			x: root.radius + root.radius * Math.cos(modelData * 2 * Math.PI / root.ticks)
			y: root.radius + root.radius * Math.sin(modelData * 2 * Math.PI / root.ticks)
			transform: Rotation {
				origin.x: root.tickWidth / 2; origin.y: 0
				axis { x: 0; y: 0; z: 1 }
				angle: 90 + 360 * modelData / root.ticks
			}
		}
	}

	Rectangle {
		width: root.tickWidth
		height: root.tickHeight
		radius: tickRadius
		color: Config._.style.widget.accent
		x: root.radius + root.radius * Math.cos((-root.angle - 90) * Math.PI / 180)
		y: root.radius + root.radius * Math.sin((-root.angle - 90) * Math.PI / 180)
		transform: Rotation {
			origin.x: root.tickWidth / 2; origin.y: 0
			axis { x: 0; y: 0; z: 1 }
			angle: -root.angle
		}
	}

	SoundEffect { id: click; source: "../sound/click.wav" }

	TurnArea {
		anchors.fill: parent
		// The spinner's angle grows counterclockwise from the top.
		onAngleChanged: if (!isNaN(angle)) animation.value = (630 - angle) % 360
		onPressed: animation.velocity = 0
		onFlicked: speed => animation.impulse(-speed)
	}
}
