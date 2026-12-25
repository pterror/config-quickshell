import QtQuick
import QtQuick.Controls as QQC
import qs

QQC.Popup {
	id: root

	readonly property var theme: Config._.style
	readonly property int motionDuration: Config._.reducedMotion ? 0 : theme.button.animationDuration

	popupType: QQC.Popup.Item

	background: PanelSurface {}

	enter: Transition {
		NumberAnimation {
			property: "opacity"
			from: 0
			to: 1
			duration: root.motionDuration
			easing.type: Easing.OutCubic
		}
	}

	exit: Transition {
		NumberAnimation {
			property: "opacity"
			to: 0
			duration: root.motionDuration
			easing.type: Easing.InCubic
		}
	}
}
