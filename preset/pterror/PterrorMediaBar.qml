import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import qs.io
import qs.component
import qs.widget
import qs.widget.connectivity
import qs.widget.dashboard
import qs
import "root:/library/Units.mjs" as Units

PanelWindow {
	id: root
	property list<var> extraGrabWindows: []
	readonly property var audio: Config.services.audio
	readonly property MprisPlayer player: Config.mpris.currentPlayer
	property Item popupButton: null
	property Component popupContent: null
	property BluetoothDevice bluetoothDevice: null

	function togglePanel(button, content) {
		if (popupButton === button) {
			popupButton = null
		} else {
			popupContent = content
			popupButton = button
		}
	}

	anchors { left: true; right: true; bottom: true }
	implicitHeight: 32 // Config._.style.hBar.height
	color: "transparent"
	Component.onCompleted: {
		if (this.WlrLayershell) {
			this.WlrLayershell.layer = WlrLayer.Bottom
			this.WlrLayershell.namespace = "shell:bar"
		}
	}

	Component { id: bluetoothPanel; BluetoothPanel {} }
	Component { id: bluetoothDevicePanel; BluetoothPanel { focusedDevice: root.bluetoothDevice } }

	LazyLoader {
		id: popupLoader
		active: !!root.popupButton

		PopupWindow {
			id: popup
			implicitWidth: contentLoader.item?.implicitWidth ?? 1
			implicitHeight: contentLoader.item?.implicitHeight ?? 1
			anchor.window: root
			anchor.rect.x: Math.max(0, Math.min(root.width - implicitWidth,
				(root.popupButton?.mapToItem(null, root.popupButton.width / 2, 0).x ?? 0) - implicitWidth / 2))
			anchor.rect.y: -implicitHeight - Config._.style.popup.gap
			extraGrabWindows: [root].concat(root.extraGrabWindows)
			visible: true
			onDismissed: Qt.callLater(() => {
				if (popupLoader.item === popup && !popup.visible) root.popupButton = null
			})

			Loader {
				id: contentLoader
				anchors.fill: parent
				sourceComponent: root.popupContent
			}
		}
	}

	component NetworkRate: BarMeter {
		id: rate
		required property bool uploading
		required property real bytesPerSecond
		required property var reading
		readonly property int iconTier: Math.min(reading.level, 3)
		readonly property color directionColor: uploading ? Config._.style.network.uploadFg : Config._.style.network.downloadFg
		readonly property real baseShade: uploading ? 0.294 : 0.4
		readonly property color baseFill: Qt.rgba(directionColor.r * baseShade, directionColor.g * baseShade,
			directionColor.b * baseShade, 107 / 255)
		readonly property list<color> tierColors: uploading
			? [baseFill, "#6b136855", "#6b257c95", "#6b5a88e1"]
			: [baseFill, "#6bab3939", "#6baa6129", "#6ba48530"]
		readonly property string unit: reading.suffix ? reading.suffix + "iB/s" : "B/s"

		Layout.fillHeight: true
		showMeter: false
		reservePercentage: false
		fraction: bytesPerSecond / (Units.byteDisplayLimit * 1024 ** iconTier)
		color: Qt.rgba(directionColor.r, directionColor.g, directionColor.b, Math.max(directionColor.a, 0.82))
		text: reading.amount + " " + (reading.suffix || "B")
		Accessible.name: uploading ? qsTr("Upload rate %1 %2").arg(reading.amount).arg(unit)
			: qsTr("Download rate %1 %2").arg(reading.amount).arg(unit)
		tintIcon: true
		iconRotation: !uploading && iconTier > 0 ? 180 : 0
		source: Config.iconUrl("flat/" + (iconTier === 0
			? (uploading ? "upload.svg" : "download.svg")
			: iconTier === 1 ? "rate_chevron.svg"
			: iconTier === 2 ? "rate_double_chevron.svg"
			: "rate_triple_chevron.svg"))

		Rectangle {
			id: track
			anchors.fill: parent
			z: -1
			radius: Config._.style.rectangle.radius
			color: rate.trackColor

			// Clip full-width shapes at the split so narrow fills keep the track's corner profile.
			Item {
				id: currentFill
				anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
				width: track.width * rate.fillFraction
				clip: true

				Rectangle {
					width: track.width
					height: track.height
					radius: track.radius
					color: rate.tierColors[rate.iconTier]
				}
			}

			Item {
				id: completedFill
				anchors { left: currentFill.right; right: parent.right; top: parent.top; bottom: parent.bottom }
				visible: rate.iconTier > 0
				clip: true

				Rectangle {
					x: -completedFill.x
					width: track.width
					height: track.height
					radius: track.radius
					color: rate.tierColors[Math.max(0, rate.iconTier - 1)]
				}
			}
		}
	}

	// Frosted-glass bottom bar: translucent tint + hairline border + soft drop
	// shadow (it floats inset from the screen edges, so unlike the top bar there's
	// margin headroom for the shadow to render into). No backdrop blur.
	Rectangle {
		id: rootRect
		anchors.fill: parent
		anchors.margins: Config._.style.hBar.margins

		color: Config._.style.bar.bg
		radius: Config._.style.hBar.radius
		border.color: Config._.style.bar.outline
		border.width: Config._.style.hBar.border

		layer.enabled: true
		layer.effect: MultiEffect {
			shadowEnabled: true
			shadowColor: Config._.style.bar.shadow
			shadowBlur: Config._.style.glass.shadowBlur
			shadowVerticalOffset: Config._.style.glass.shadowVerticalOffset
			shadowHorizontalOffset: Config._.style.glass.shadowHorizontalOffset
			blurEnabled: false
		}

		RowLayout {
			id: systemMeters
			implicitHeight: parent.height
			anchors.left: parent.left

			Repeater {
				model: ["cpu", "io", "memory"]

				MediaBarButton {
					id: meter
					activeButton: root.popupButton
					onPanelRequested: (button, panel) => root.togglePanel(button, panel)
					required property string modelData
					readonly property bool cpu: modelData === "cpu"
					readonly property bool ioWait: modelData === "io"
					toolTip: Config.speak(cpu ? qsTr("CPU usage") : ioWait ? qsTr("I/O wait") : qsTr("Memory usage"))
					Accessible.name: qsTr("%1 %2").arg(toolTip).arg(meterReading.text)
					panel: Component {
						SystemMeterDetails {
							metric: meter.modelData
							title: meter.toolTip
							reading: meterReading
						}
					}

					BarMeter {
						id: meterReading
						anchors.fill: parent
						source: Config.iconUrl(meter.cpu ? "flat/cpu.svg" : meter.ioWait ? "flat/disk_io.svg" : "flat/memory.svg")
						fraction: meter.cpu ? CPUInfo.activeSec / CPUInfo.totalSec
							: meter.ioWait ? CPUInfo.iowaitFraction : MemoryInfo.used / MemoryInfo.total
						text: qsTr("%1%").arg(Math.floor(fillFraction * 100))
					}
				}
			}
		}

		RowLayout {
			width: Math.max(0, Math.min(implicitWidth, rightRow.x - systemMeters.width - 2 * spacing))
			x: Math.max(systemMeters.width + spacing, Math.min((parent.width - width) / 2, rightRow.x - width - spacing))
			height: parent.height
			anchors.verticalCenter: parent.verticalCenter
			clip: true

			MediaTransport {
				visible: !!root.player && rightRow.x - systemMeters.width - 2 * parent.spacing >= implicitWidth + 80
				player: root.player
				buttonSize: 24
				iconSize: Config._.style.trayStatus.iconSize
				spacing: 0
			}

			MediaBarButton {
				activeButton: root.popupButton
				onPanelRequested: (button, panel) => root.togglePanel(button, panel)
				Layout.fillWidth: true
				Layout.minimumWidth: 0
				// Layouts round widths, and rounding down would cut the text.
				Layout.preferredWidth: Math.ceil(mediaText.implicitWidth) + Config._.style.button.margins * 2
				Accessible.name: qsTr("Media controls")
				Accessible.description: mediaText.text
				toolTip: mediaText.text
				panel: Component { MediaControls {} }

				Text {
					id: mediaText
					anchors.fill: parent
					verticalAlignment: Text.AlignVCenter
					elide: Text.ElideRight
					textFormat: Text.PlainText
					text: [root.player?.trackTitle, root.player?.trackArtist].filter(Boolean).join(" · ")
						|| root.player?.identity || Config.speak(qsTr("Media"))
				}
			}
		}

		RowLayout {
			id: rightRow
			readonly property int rateWidth: {
				let magnitudeWidth = 0
				for (let value = 0; value < Units.byteDisplayLimit; ++value)
					magnitudeWidth = Math.max(magnitudeWidth, rateMetrics.advanceWidth(String(value)))
				for (let tenth = 1; tenth < Units.byteDecimalLimit * 10; ++tenth)
					magnitudeWidth = Math.max(magnitudeWidth, rateMetrics.advanceWidth(String(tenth / 10)))
				let unitWidth = 0
				for (const suffix of Units.byteSuffixes)
					unitWidth = Math.max(unitWidth, rateMetrics.advanceWidth(" " + (suffix || "B")))
				return Math.ceil(magnitudeWidth + unitWidth)
			}
			implicitHeight: parent.height
			anchors.right: parent.right

			Repeater {
				model: [false, true]

				MediaBarButton {
					id: meter
					activeButton: root.popupButton
					onPanelRequested: (button, panel) => root.togglePanel(button, panel)
					required property bool modelData
					readonly property bool microphone: modelData
					readonly property real volume: microphone ? root.audio.micVolume : root.audio.volume
					readonly property string deviceName: (microphone ? root.audio.micName : root.audio.name) ?? ""
					toolTip: Config.speak(microphone ? qsTr("Microphone volume") : qsTr("Output volume"))
					Accessible.name: qsTr("%1 %2").arg(toolTip).arg(reading.text)
					panel: Component { VolumeControls { channel: meter.microphone ? "input" : "output" } }

					BarMeter {
						id: reading
						anchors.fill: parent
						fraction: meter.volume
						text: qsTr("%1%").arg(Math.round(meter.volume * 100))
						source: meter.microphone
							? Config.iconUrl(root.audio.micMuted ? "flat/microphone_muted.svg" : "flat/microphone.svg")
							: root.audio.muted ? Config.iconUrl("flat/speaker_muted.svg")
							: fraction < 0.25 ? Config.iconUrl("flat/speaker_volume_very_low.svg")
							: fraction < 0.50 ? Config.iconUrl("flat/speaker_volume_low.svg")
							: fraction < 0.75 ? Config.iconUrl("flat/speaker_volume_medium.svg")
							: Config.iconUrl("flat/speaker_volume_high.svg")

						WheelHandler {
							enabled: !!meter.deviceName
							onWheel: event => {
								const delta = event.angleDelta.y / 120
								if (!delta) return
								const volume = Math.max(0, Math.min(Math.max(1, meter.volume), meter.volume + 0.05 * delta))
								if (meter.microphone) root.audio.setMicVolume(volume)
								else root.audio.setVolume(volume)
							}
						}
					}
				}
			}

			BluetoothStatus {
				maxDeviceWidth: Math.floor(root.width / 3)
				activeButton: root.popupButton
				onPanelRequested: (button, device) => {
					root.bluetoothDevice = device
					root.togglePanel(button, device ? bluetoothDevicePanel : bluetoothPanel)
				}
			}

			MediaBarButton {
				activeButton: root.popupButton
				onPanelRequested: (button, panel) => root.togglePanel(button, panel)
				Accessible.name: qsTr("Network settings")
				toolTip: NetworkManager.accessPoint?.name || StandaloneWifi.currentName || NetworkManager.network || Config.speak(qsTr("Network settings"))
				panel: Component { NetworkPanel {} }

				BarMeter {
					anchors.fill: parent
					showMeter: NetworkManager.wifiConnected
					reservePercentage: showMeter
					fraction: NetworkManager.strength / 100
					text: showMeter ? qsTr("%1%").arg(NetworkManager.strength) : ""
					source: NetworkManager.wifiConnected
						? NetworkManager.strength < 33 ? Config.iconUrl("flat/wifi_low.svg")
						: NetworkManager.strength < 67 ? Config.iconUrl("flat/wifi_medium.svg")
						: Config.iconUrl("flat/wifi_high.svg")
						: NetworkManager.ethernetConnected ? Config.iconUrl("flat/network_wired.svg")
						: Config.iconUrl("flat/wifi_disconnected.svg")
				}
			}

			MediaBarButton {
				activeButton: root.popupButton
				onPanelRequested: (button, panel) => root.togglePanel(button, panel)
				Accessible.name: qsTr("Notifications")
				toolTip: Config.speak([NotificationStore.unreadCount ? qsTr("%1 unread").arg(NotificationStore.unreadCount) : qsTr("Notifications"),
					NotificationStore.doNotDisturb ? qsTr("Do not disturb is on") : ""].filter(Boolean).join(" · "))
				panel: Component {
					NotificationsWidget {
						x: 0
						y: 0
						implicitWidth: 380
						preferredContentHeight: 440
						readonly property int unread: NotificationStore.unreadCount
						onUnreadChanged: if (unread) Qt.callLater(NotificationStore.markAllRead)
						Component.onCompleted: NotificationStore.markAllRead()
					}
				}

				BarMeter {
					anchors.fill: parent
					showMeter: false
					reservePercentage: false
					color: Config._.style.widget.accent
					text: NotificationStore.unreadCount > 99 ? qsTr("99+") : NotificationStore.unreadCount || ""
					source: Config.iconUrl(NotificationStore.doNotDisturb ? "flat/bell_off.svg" : "flat/bell.svg")
				}
			}

			FontMetrics {
				id: rateMetrics
				font: uploadRate.font
			}

			NetworkRate {
				id: uploadRate
				uploading: true
				minimumLabelWidth: rightRow.rateWidth
				bytesPerSecond: NetworkInfo.uploadSec
				reading: NetworkInfo.uploadRate
			}

			NetworkRate {
				uploading: false
				minimumLabelWidth: rightRow.rateWidth
				bytesPerSecond: NetworkInfo.downloadSec
				reading: NetworkInfo.downloadRate
			}
		}
	}
}
