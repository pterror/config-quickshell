import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.component
import qs

DashboardWidget {
	id: root
	implicitWidth: 248
	minimumContentWidth: implicitWidth
	minimumContentHeight: preferredContentHeight
	preferredContentHeight: 144
	readonly property var audio: Config.services.audio

	ColumnLayout {
		anchors.fill: parent
		spacing: 2

		Repeater {
			model: [qsTr("Output"), qsTr("Microphone")]

			RowLayout {
				required property int index
				required property string modelData
				readonly property bool input: index === 1
				readonly property bool muted: input ? root.audio.micMuted : root.audio.muted
				Layout.fillWidth: true
				enabled: !!(input ? root.audio.micName : root.audio.name)

				Text {
					Layout.preferredWidth: 68
					text: parent.modelData
					color: Config._.style.panel.fg
					elide: Text.ElideRight
				}

				QQC.Slider {
					Layout.fillWidth: true
					value: parent.input ? root.audio.micVolume : root.audio.volume
					Accessible.name: parent.modelData
					onMoved: {
						if (parent.input) root.audio.setMicVolume(value)
						else root.audio.setVolume(value)
					}
				}

				QQC.Button {
					text: parent.muted ? qsTr("Unmute") : qsTr("Mute")
					onClicked: {
						if (parent.input) root.audio.toggleMicMute()
						else root.audio.toggleMute()
					}
				}
			}
		}
	}
}
