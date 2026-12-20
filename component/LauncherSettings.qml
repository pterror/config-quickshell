import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs
import qs.io.search

Flickable {
	id: root

	readonly property var settings: Config.launcher
	readonly property var theme: Config._.style
	readonly property var choices: [
		...SearchProviders.providers.filter(provider => provider.available).map(provider => ({
			key: provider.settingKey,
			label: provider.settingsLabel,
			order: provider.order,
			defaultValue: provider.enabledByDefault,
		})),
		{ key: "files", label: qsTr("File search"), order: 50 },
		{ key: "fileShowHidden", label: qsTr("Include hidden files"), requires: "files", order: 60 },
		{ key: "currencyConversions", label: qsTr("Currency conversions"), order: 100 },
		{ key: "weather", label: qsTr("Weather and locations"), order: 110 },
		{ key: "stockLinks", label: qsTr("Stock quotes and links"), order: 120 },
		{ key: "domainLinks", label: qsTr("Domain links"), order: 130 },
		{ key: "domainSuggestions", label: qsTr("Suggest domains from words"), requires: "domainLinks", order: 140 },
	].sort((a, b) => a.order - b.order)

	clip: true
	contentWidth: width
	contentHeight: fields.implicitHeight
	boundsBehavior: Flickable.StopAtBounds
	QQC.ScrollBar.vertical: QQC.ScrollBar {
		palette.mid: root.theme.primaryFg
	}

	property var pendingTextSettings: null

	function currentTextSettings() {
		const parsedDepth = Number(fileDepth.text)
		return {
			defaultCity: city.text.trim(),
			stockApiKey: quoteKey.text.trim(),
			fileFolder: fileFolder.text.trim(),
			fileDepth: fileDepth.acceptableInput && Number.isSafeInteger(parsedDepth) ? parsedDepth : settings.fileDepth,
		}
	}

	function scheduleSave() {
		pendingTextSettings = currentTextSettings()
		saveDelay.restart()
	}

	function save() {
		saveDelay.stop()
		pendingTextSettings = currentTextSettings()
		applyPendingSettings()
	}

	function applyPendingSettings() {
		const next = pendingTextSettings
		if (!next) return
		pendingTextSettings = null
		if (settings.defaultCity === next.defaultCity && settings.stockApiKey === next.stockApiKey
			&& settings.fileFolder === next.fileFolder && settings.fileDepth === next.fileDepth) return
		Config.setLauncherSettings(next)
	}

	Timer {
		id: saveDelay
		interval: 280
		onTriggered: root.applyPendingSettings()
	}

	Component.onDestruction: applyPendingSettings()

	ColumnLayout {
		id: fields
		width: root.width - root.theme.panel.margins
		spacing: root.theme.widget.margins

		Repeater {
			model: root.choices

			RowLayout {
				required property var modelData
				Layout.fillWidth: true
				spacing: root.theme.panel.margins

				SettingsLabel {
					Layout.fillWidth: true
					text: modelData.label
				}

				Switch {
					checked: root.settings[modelData.key] ?? modelData.defaultValue
					Accessible.name: modelData.label
					enabled: !modelData.requires || root.settings[modelData.requires]
					onToggled: Config.setLauncherSettings({ [modelData.key]: checked })
				}
			}
		}

		SettingsLabel {
			Layout.topMargin: root.theme.panel.margins
			text: qsTr("File search folders (one per line)")
		}

		QQC.TextArea {
			id: fileFolder
			Accessible.name: qsTr("File search folders")
			Layout.fillWidth: true
			implicitHeight: Math.max(60, contentHeight + topPadding + bottomPadding)
			text: root.settings.fileFolder
			enabled: root.settings.files
			selectByMouse: true
			wrapMode: TextEdit.WrapAnywhere
			color: root.theme.widget.fg
			font.family: Config._.font.family
			font.pointSize: root.theme.widget.fontSize
			selectionColor: root.theme.textSelection.bg
			selectedTextColor: root.theme.widget.fg
			onTextChanged: if (activeFocus) root.scheduleSave()
			onActiveFocusChanged: if (!activeFocus && saveDelay.running) root.save()

			background: Rectangle {
				radius: root.theme.widget.radius
				color: root.theme.primaryBg
				border.color: fileFolder.activeFocus ? root.theme.glass.borderHover : root.theme.widget.outline
				border.width: root.theme.widget.border
			}
		}

		SettingsLabel {
			Layout.fillWidth: true
			visible: root.settings.files && !fileFolder.text.trim()
			text: qsTr("Home’s top level, Desktop, Documents, and Downloads")
		}

		SettingsLabel {
			text: qsTr("Search depth (−1 for unlimited)")
		}

		LauncherField {
			id: fileDepth
			Accessible.name: qsTr("Search depth")
			Layout.fillWidth: true
			text: String(root.settings.fileDepth)
			enabled: root.settings.files
			validator: IntValidator { bottom: -1 }
			onTextEdited: root.scheduleSave()
			onEditingFinished: root.save()
		}

		SettingsLabel {
			Layout.topMargin: root.theme.panel.margins
			text: qsTr("Default weather city")
		}

		LauncherField {
			id: city
			Accessible.name: qsTr("Default weather city")
			Layout.fillWidth: true
			onTextEdited: root.scheduleSave()
			onEditingFinished: root.save()
			text: root.settings.defaultCity
			enabled: root.settings.weather
		}

		SettingsLabel {
			Layout.topMargin: root.theme.panel.margins
			text: qsTr("Twelve Data API key")
		}

		LauncherField {
			id: quoteKey
			Accessible.name: qsTr("Twelve Data API key")
			Layout.fillWidth: true
			onTextEdited: root.scheduleSave()
			onEditingFinished: root.save()
			text: root.settings.stockApiKey
			placeholderText: qsTr("Optional · saved locally")
			echoMode: TextInput.Password
			enabled: root.settings.stockLinks
		}

		SettingsLabel {
			Layout.fillWidth: true
			text: qsTr("Get a quote key from Twelve Data")
			wrapMode: Text.Wrap
			elide: Text.ElideNone
			color: root.theme.accentFg

			TapHandler { onTapped: Qt.openUrlExternally("https://twelvedata.com/") }
		}
	}

	component SettingsLabel: Text {
		Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
		elide: Text.ElideRight
		font.family: Config._.font.family
		font.pointSize: root.theme.widget.fontSize
		color: root.theme.widget.fg
	}
}
