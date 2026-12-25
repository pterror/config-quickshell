import QtQuick
import QtQuick.Layouts
import qs.component
import qs

Item {
	id: root
	property string channel: ""
	property var config: Config.services.audio
	property real labelPointSize: Config._.style.widget.fontSize
	property color labelColor: Config._.style.widget.fg
	property real contentMargins: Config._.style.panel.margins
	implicitWidth: content.implicitWidth + 2 * contentMargins
	implicitHeight: content.implicitHeight + 2 * contentMargins

	ColumnLayout {
		id: content
		anchors.fill: parent
		anchors.margins: root.contentMargins

		Repeater {
			model: root.channel ? [root.channel] : ["output", "input"]

			ColumnLayout {
				id: channelControls
				required property string modelData
				readonly property bool microphone: modelData === "input"
				readonly property string label: microphone ? qsTr("Microphone") : qsTr("Output")
				readonly property string device: (microphone ? root.config.micName : root.config.name) ?? ""
				readonly property bool muted: microphone ? root.config.micMuted : root.config.muted
				readonly property real volume: microphone ? root.config.micVolume : root.config.volume
				Layout.fillWidth: true
				spacing: 0

				RowLayout {
					Layout.fillWidth: true

					Text {
						font.bold: true
					font.pointSize: root.labelPointSize
					color: root.labelColor
						text: channelControls.label
					}

					Text {
						Layout.fillWidth: true
						Layout.minimumWidth: 0
						Layout.maximumWidth: 220
						elide: Text.ElideRight
						horizontalAlignment: Text.AlignRight
						textFormat: Text.PlainText
					font.pointSize: root.labelPointSize
					color: root.labelColor
						text: channelControls.device || qsTr("Unavailable")
					}
				}

				RowLayout {
					Layout.fillWidth: true
					enabled: !!channelControls.device

					BarSlider {
						id: volumeSlider
						Layout.fillWidth: true
						Layout.preferredWidth: 4 * implicitHeight
						value: channelControls.volume
						text: qsTr("%1%").arg(Math.round((pressed ? value : channelControls.volume) * 100))
						Accessible.name: qsTr("%1 volume").arg(channelControls.label)
						onMoved: {
							if (channelControls.microphone) root.config.setMicVolume(value)
							else root.config.setVolume(value)
						}
					}

					HoverIcon {
						Layout.preferredWidth: size
						Layout.preferredHeight: size
						maxSize: Config._.style.trayStatus.iconSize
						Accessible.name: channelControls.muted
							? qsTr("Unmute %1").arg(channelControls.label)
							: qsTr("Mute %1").arg(channelControls.label)
						source: channelControls.microphone
							? Config.iconUrl(channelControls.muted ? "flat/microphone_muted.svg" : "flat/microphone.svg")
							: channelControls.muted ? Config.iconUrl("flat/speaker_muted.svg")
							: channelControls.volume < 0.25 ? Config.iconUrl("flat/speaker_volume_very_low.svg")
							: channelControls.volume < 0.50 ? Config.iconUrl("flat/speaker_volume_low.svg")
							: channelControls.volume < 0.75 ? Config.iconUrl("flat/speaker_volume_medium.svg")
							: Config.iconUrl("flat/speaker_volume_high.svg")
						onClicked: {
							if (channelControls.microphone) root.config.toggleMicMute()
							else root.config.toggleMute()
						}
					}
				}
			}
		}
	}
}
