import QtQuick
import qs
import qs.io
import "../library/Angles.mjs" as Angles

// A clock whose hands can be dragged, as an input for a time. Let go of a hand and it swings back
// to the real time, taking `value` with it.
Rectangle {
	id: root
	property int radius: 128
	property int tickHeight: 24
	property int tickWidth: 6
	property int tickRadius: 2
	property bool secondHandVisible: true
	property bool minuteHandVisible: true
	property bool hourHandVisible: true
	property real actualSecondAngle: -(Number(new Date()) / 1000 % 60 * (360 / 60))
	property real actualMinuteAngle: -(Number(Time.rawTime) / 60000 % 60 * (360 / 60))
	property real actualHourAngle: -((Number(Time.rawTime) - Time.time.getTimezoneOffset() * 60000) / 3600000 % 24 * (360 / 12))
	property real secondAngle: actualSecondAngle
	property real minuteAngle: actualMinuteAngle
	property real hourAngle: actualHourAngle
	property real minAmplitude: 0.1
	property real dragDuration: 4 // in seconds
	// The time the hands show, in ms since the epoch, like the value of a slider without ends. It
	// can only be read, because the hands rest at the real time.
	readonly property alias value: root._value
	readonly property real from: -Infinity
	readonly property real to: Infinity
	// What increase() and decrease() move the minute hand by, in ms.
	property real stepSize: 60000
	readonly property bool pressed: area.pressed || hourArea.pressed || minuteArea.pressed || secondArea.pressed
	// How far `value` is from the real time, in ms. Exactly 0 while the hands are at rest.
	property real offset: 0
	// Fires while a hand is dragged or swings back, and once more when `offset` is back at 0.
	signal moved()
	property real _value: Date.now()
	property bool hourDragged: false
	property real hourDragAmplitude: 0
	property real hourDragAngle: 0
	property real hourDragStartTime: 0
	property real hourDragDecaySec: 0
	property bool minuteDragged: false
	property real minuteDragAmplitude: 0
	property real minuteDragAngle: 0
	property real minuteDragStartTime: 0
	property real minuteDragDecaySec: 0
	property bool secondDragged: false
	property real secondDragAmplitude: 0
	property real secondDragAngle: 0
	property real secondDragStartTime: 0
	property real secondDragDecaySec: 0
	implicitWidth: radius * 2
	implicitHeight: radius * 2
	color: "transparent"

	function increase() { _turnMinutes(stepSize) }
	function decrease() { _turnMinutes(-stepSize) }

	function _turnMinutes(milliseconds: real) {
		minuteAngle = minuteAngle - milliseconds / 60000 * 6
		startMinuteSpring()
	}

	FrameAnimation {
		running: secondHandVisible || hourDragged || minuteDragged || secondDragged
		onTriggered: {
			actualSecondAngle = -(Number(new Date()) / 1000 % 60 * (360 / 60))
			if (hourDragged) {
				hourDragAmplitude *= Math.pow(hourDragDecaySec, frameTime)
				const deltaTime = (new Date() - hourDragStartTime) / 1000
				const delta = hourDragAmplitude * Math.cos(deltaTime * 2 * Math.PI)
				hourAngle = actualHourAngle + delta
				if (Math.abs(hourDragAmplitude) < minAmplitude) {
					hourAngle = Qt.binding(() => actualHourAngle)
					hourDragged = false
				}
			}
			if (minuteDragged) {
				minuteDragAmplitude *= Math.pow(minuteDragDecaySec, frameTime)
				const deltaTime = (new Date() - minuteDragStartTime) / 1000
				const delta = minuteDragAmplitude * Math.cos(deltaTime * 2 * Math.PI)
				minuteAngle = actualMinuteAngle + delta
				if (Math.abs(minuteDragAmplitude) < minAmplitude) {
					minuteAngle = Qt.binding(() => actualMinuteAngle)
					minuteDragged = false
				}
			}
			if (secondDragged) {
				secondDragAmplitude *= Math.pow(secondDragDecaySec, frameTime)
				const deltaTime = (new Date() - secondDragStartTime) / 1000
				const delta = secondDragAmplitude * Math.cos(deltaTime * 2 * Math.PI)
				secondAngle = actualSecondAngle + delta
				if (Math.abs(secondDragAmplitude) < minAmplitude) {
					secondAngle = Qt.binding(() => actualSecondAngle)
					secondDragged = false
				}
			}
			let offset = 0
			if (
				secondAngle !== actualSecondAngle ||
				minuteAngle !== actualMinuteAngle ||
				hourAngle !== actualHourAngle
			) {
				offset =
					(actualHourAngle - hourAngle) / 30 /* 1 / 30 = 12 / 360 */ * 3600000 +
					(actualMinuteAngle - minuteAngle) / 6 /* 1 / 6 = 60 / 360 */ * 60000 +
					(actualSecondAngle - secondAngle) / 6 /* 1 / 6 = 60 / 360 */ * 1000
			}
			const changed = offset !== 0 || root.offset !== 0
			root.offset = offset
			_value = Date.now() + offset
			if (changed) moved()
		}
	}

	MouseArea {
		id: area
		property string draggingHand: ""
		anchors.fill: parent
		onPressed: {
			const x = mouseX - radius
			const y = mouseY - radius
			const r2 = x * x + y * y
			if (r2 > radius * radius) {} // ignore
			else if (r2 > (radius - tickHeight) ** 2) { draggingHand = "second" }
			else if (r2 > (radius - tickHeight * 2) ** 2) { draggingHand = "minute" }
			else if (r2 > (radius - tickHeight * 3) ** 2) { draggingHand = "hour" }
		}
		onPositionChanged: {
			if (draggingHand === "") { return }
			const coord = Qt.point(mouseX, mouseY)
			switch (draggingHand) {
				case "hour": { updateHourDrag(coord); break }
				case "minute": { updateMinuteDrag(coord); break }
				case "second": { updateSecondDrag(coord); break }
			}
		}
		onReleased: release()
		onCanceled: release()

		function release() {
			switch (draggingHand) {
				case "hour": { startHourSpring(); break }
				case "minute": { startMinuteSpring(); break }
				case "second": { startSecondSpring(); break }
			}
			draggingHand = ""
		}
	}

	Repeater {
		model: 12

		Rectangle {
			required property int modelData
			width: root.tickWidth
			height: root.tickHeight
			radius: tickRadius
			color: Config._.style.widget.bg
			x: root.radius + root.radius * Math.cos(modelData * 2 * Math.PI / 12)
			y: root.radius + root.radius * Math.sin(modelData * 2 * Math.PI / 12)
			transform: Rotation {
				origin.x: root.tickWidth / 2; origin.y: 0; axis { x: 0; y: 0; z: 1 }
				angle: 90 + 360 * modelData / 12
			}
		}
	}

	Rectangle {
		visible: hourHandVisible
		width: root.tickWidth
		height: root.tickHeight
		radius: tickRadius
		property int innerRadius: root.radius - tickHeight * 2
		color: Config._.style.widget.accent
		x: root.radius + innerRadius * Math.cos((-root.hourAngle - 90) * Math.PI / 180)
		y: root.radius + innerRadius * Math.sin((-root.hourAngle - 90) * Math.PI / 180)
		transform: Rotation {
			origin.x: root.tickWidth / 2; origin.y: 0; axis { x: 0; y: 0; z: 1 }
			angle: -root.hourAngle
		}
		MouseArea {
			id: hourArea
			anchors.fill: parent
			anchors.leftMargin: -8
			anchors.rightMargin: -8
			cursorShape: Qt.PointingHandCursor
			onReleased: startHourSpring()
			onCanceled: startHourSpring()
			onPositionChanged: updateHourDrag(mapToItem(root, mouseX, mouseY))
		}
	}

	// Turns a hand the shorter way to a point. The angles of hands grow counterclockwise from the top.
	function _follow(angle: real, coord: point): real {
		return angle - Angles.turn(-angle - 90, Angles.pointerAngle(coord.x - radius, coord.y - radius))
	}

	function startHourSpring() {
		if (hourAngle === actualHourAngle) return
		hourDragged = true
		hourDragStartTime = Number(new Date())
		hourDragAmplitude = hourAngle - actualHourAngle
		hourDragDecaySec =
			Math.pow(Math.abs(minAmplitude / hourDragAmplitude), 1 / dragDuration) || 0
	}

	function updateHourDrag(coord) {
		hourDragged = false
		hourAngle = _follow(hourAngle, coord)
	}

	Rectangle {
		visible: minuteHandVisible
		width: root.tickWidth
		height: root.tickHeight
		radius: tickRadius
		property int innerRadius: root.radius - tickHeight
		color: Config._.style.widget.accent
		x: root.radius + innerRadius * Math.cos((-root.minuteAngle - 90) * Math.PI / 180)
		y: root.radius + innerRadius * Math.sin((-root.minuteAngle - 90) * Math.PI / 180)
		transform: Rotation {
			origin.x: root.tickWidth / 2; origin.y: 0; axis { x: 0; y: 0; z: 1 }
			angle: -root.minuteAngle
		}
		MouseArea {
			id: minuteArea
			anchors.fill: parent
			anchors.leftMargin: -8
			anchors.rightMargin: -8
			cursorShape: Qt.PointingHandCursor
			onReleased: startMinuteSpring()
			onCanceled: startMinuteSpring()
			onPositionChanged: updateMinuteDrag(mapToItem(root, mouseX, mouseY))
		}
	}

	function startMinuteSpring() {
		if (minuteAngle === actualMinuteAngle) return
		minuteDragged = true
		minuteDragStartTime = Number(new Date())
		minuteDragAmplitude = minuteAngle - actualMinuteAngle
		minuteDragDecaySec =
			Math.pow(Math.abs(minAmplitude / minuteDragAmplitude), 1 / dragDuration)
	}

	function updateMinuteDrag(coord) {
		minuteDragged = false
		minuteAngle = _follow(minuteAngle, coord)
	}

	Rectangle {
		visible: secondHandVisible
		width: root.tickWidth
		height: root.tickHeight
		radius: tickRadius
		color: Config._.style.widget.accent
		x: root.radius + root.radius * Math.cos((-root.secondAngle - 90) * Math.PI / 180)
		y: root.radius + root.radius * Math.sin((-root.secondAngle - 90) * Math.PI / 180)
		transform: Rotation {
			origin.x: root.tickWidth / 2; origin.y: 0; axis { x: 0; y: 0; z: 1 }
			angle: -root.secondAngle
		}
		MouseArea {
			id: secondArea
			anchors.fill: parent
			anchors.leftMargin: -8
			anchors.rightMargin: -8
			cursorShape: Qt.PointingHandCursor
			onReleased: startSecondSpring()
			onCanceled: startSecondSpring()
			onPositionChanged: updateSecondDrag(mapToItem(root, mouseX, mouseY))
		}
	}

	function startSecondSpring() {
		if (secondAngle === actualSecondAngle) return
		secondDragged = true
		secondDragStartTime = Number(new Date())
		secondDragAmplitude = secondAngle - actualSecondAngle
		secondDragDecaySec =
			Math.pow(Math.abs(minAmplitude / secondDragAmplitude), 1 / dragDuration) || 0
	}

	function updateSecondDrag(coord) {
		secondDragged = false
		secondAngle = _follow(secondAngle, coord)
	}
}
