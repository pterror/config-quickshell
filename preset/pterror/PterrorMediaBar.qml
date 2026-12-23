import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.io
import qs.component
import qs.widget
import qs.widget.connectivity
import qs
import "root:/library/Units.mjs" as Units

PanelWindow {
	id: root
	property list<var> extraGrabWindows: []
	readonly property var audio: Config.services.audio
	anchors { left: true; right: true; bottom: true }
	implicitHeight: 32 // Config._.style.hBar.height
	color: "transparent"
	Component.onCompleted: {
		if (this.WlrLayershell) {
			this.WlrLayershell.layer = WlrLayer.Bottom
			this.WlrLayershell.namespace = "shell:bar"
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
			color: "#10e0ffff"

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

			BarMeter {
				Layout.fillHeight: true
				source: Config.iconUrl("flat/cpu.svg")
				fraction: CPUInfo.activeSec / CPUInfo.totalSec
				text: qsTr("%1%").arg(Math.floor(fillFraction * 100))
				Accessible.name: qsTr("CPU usage %1").arg(text)
			}

			BarMeter {
				Layout.fillHeight: true
				source: Config.iconUrl("flat/disk_io.svg")
				fraction: CPUInfo.iowaitFraction
				text: qsTr("%1%").arg(Math.floor(fillFraction * 100))
				Accessible.name: qsTr("I/O wait %1").arg(text)
			}

			BarMeter {
				Layout.fillHeight: true
				source: Config.iconUrl("flat/memory.svg")
				fraction: MemoryInfo.used / MemoryInfo.total
				text: qsTr("%1%").arg(Math.floor(fillFraction * 100))
				Accessible.name: qsTr("Memory usage %1").arg(text)
			}
		}

		RowLayout {
			width: Math.max(0, Math.min(implicitWidth, rightRow.x - systemMeters.width - 2 * spacing))
			x: Math.max(systemMeters.width + spacing, Math.min((parent.width - width) / 2, rightRow.x - width - spacing))
			implicitHeight: parent.height
			anchors.verticalCenter: parent.verticalCenter
			clip: true

			RowLayout {
				Layout.fillWidth: true
				Layout.minimumWidth: 0
				Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

				HoverItem {
					Layout.fillWidth: true
					Layout.minimumWidth: 0
					onClicked: {
						if (!mediaControlsLoader.active) mediaControlsLoader.loading = true;
						else mediaControlsLoader.active = false;
					}

					Text {
						id: mediaText
						width: parent.width
						elide: Text.ElideRight
						text: ((Config.mpris.currentPlayer?.metadata["xesam:title"] ?? "") + " - " + (Config.mpris.currentPlayer?.metadata["xesam:artist"].join(", ") ?? "")).normalize("NFKC").toLowerCase()
						LazyLoader {
							id: mediaControlsLoader
							PopupWindow {
								anchor.window: root
								anchor.rect.x: mediaText.mapToItem(rootRect, mediaText.width / 2, 0).x - mediaControls.width / 2
								anchor.rect.y: -mediaControls.height - Config._.style.popup.gap
								extraGrabWindows: [root].concat(root.extraGrabWindows)
								visible: true
								// Keep the loader's active/loading toggle in sync when
								// HyprlandFocusGrab closes this popup via an outside click
								// (see PopupWindow.dismissed doc comment).
								onDismissed: Qt.callLater(() => mediaControlsLoader.active = false)
								MediaControls { id: mediaControls }
							}
						}
					}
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

			HoverItem {
				id: volumeButton
				Layout.fillHeight: true
				contentMargin: 0
				background: null
				Accessible.name: qsTr("Audio settings")
				active: volumeControlsLoader.active
				onClicked: volumeControlsLoader.active = !volumeControlsLoader.active

				RowLayout {
					anchors.fill: parent

					BarMeter {
						Layout.fillHeight: true
						fraction: root.audio.volume
						text: qsTr("%1%").arg(Math.round(root.audio.volume * 100))
						source: root.audio.muted ? Config.iconUrl("flat/speaker_muted.svg") :
							root.audio.volume < 0.25 ? Config.iconUrl("flat/speaker_volume_very_low.svg") :
							root.audio.volume < 0.50 ? Config.iconUrl("flat/speaker_volume_low.svg") :
							root.audio.volume < 0.75 ? Config.iconUrl("flat/speaker_volume_medium.svg") :
							Config.iconUrl("flat/speaker_volume_high.svg")
					}

					BarMeter {
						Layout.fillHeight: true
						fraction: root.audio.micVolume
						text: qsTr("%1%").arg(Math.round(root.audio.micVolume * 100))
						source: root.audio.micMuted ? Config.iconUrl("flat/microphone_muted.svg") : Config.iconUrl("flat/microphone.svg")
					}
				}
			}

			LazyLoader {
				id: volumeControlsLoader

				PopupWindow {
					anchor.window: root
					anchor.rect.x: volumeButton.mapToItem(rootRect, volumeButton.width / 2, 0).x - volumeControls.width / 2
					anchor.rect.y: -volumeControls.height - Config._.style.popup.gap
					extraGrabWindows: [root].concat(root.extraGrabWindows)
					visible: true
					onDismissed: Qt.callLater(() => volumeControlsLoader.active = false)

					VolumeControls { id: volumeControls }
				}
			}

			BluetoothStatus {
				anchorWindow: root
				anchorItem: rootRect
				extraGrabWindows: [root].concat(root.extraGrabWindows)
			}

			HoverItem {
				id: networkButton
				Layout.fillHeight: true
				contentMargin: 0
				background: null
				Accessible.name: qsTr("Network settings")
				toolTip: NetworkManager.accessPoint?.name || StandaloneWifi.currentName || NetworkManager.network || qsTr("Network settings")
				toolTipBelow: false
				active: networkLoader.active
				onClicked: networkLoader.active = !networkLoader.active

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

			LazyLoader {
				id: networkLoader

				PopupWindow {
					anchor.window: root
					anchor.rect.x: Math.max(0, Math.min(root.width - panel.width,
						networkButton.mapToItem(null, networkButton.width / 2, 0).x - panel.width / 2))
					anchor.rect.y: -panel.height - Config._.style.popup.gap
					extraGrabWindows: [root].concat(root.extraGrabWindows)
					visible: true
					onDismissed: Qt.callLater(() => networkLoader.active = false)

					NetworkPanel { id: panel; anchors.fill: parent }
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
