import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.component
import qs.io
import qs

DashboardWidget {
	id: root
	implicitWidth: 300
	preferredContentHeight: 210
	minimumContentHeight: Math.max(100, title.implicitHeight + 60)
	customizeText: true

	readonly property string mode: settings.mode || "active"
	readonly property var windows: (Compositor.toplevels?.values ?? []).map((handle, index) => {
		const source = Compositor.isHyprland ? handle.wayland : handle
		const title = handle.title || source?.title || ""
		const app = source?.appId || handle.lastIpcObject?.class || ""
		const workspace = handle.workspace?.name
			?? WindowIndex.clientsData.find(client => client.toplevel === source && source)?.workspace.name ?? ""
		return {
			handle, source, title, app, workspace,
			key: String(handle.address || JSON.stringify([app, title, index])),
		}
	})
	readonly property var target: {
		if (mode === "active") return windows.find(window => window.handle === Compositor.activeToplevel) ?? null
		if (mode === "window") return windows.find(window => window.handle === selectedHandle) ?? null
		const terms = String(settings.query ?? "").trim().toLowerCase().split(/\s+/).filter(Boolean)
		if (!terms.length) return null
		return windows.find(window => {
			const appName = window.app ? DesktopEntries.byId(window.app)?.name : ""
			const searchable = [window.title, window.app, appName, window.workspace].join(" ").toLowerCase()
			return terms.every(term => searchable.includes(term))
		}) ?? null
	}
	property var selectedHandle: null
	property bool selectionResolved: false
	readonly property string selectionKey: settings.windowKey ?? ""
	property var windowChoices: []
	readonly property string emptyMessage: mode === "window" ? (selectionResolved ? qsTr("Selected window closed") : qsTr("Choose an open window in settings"))
		: mode === "query" ? (String(settings.query ?? "").trim() ? qsTr("No matching window") : qsTr("Enter a window query in settings"))
		: qsTr("No active window")

	function restoreSelection() {
		selectedHandle = windows.find(window => window.key === selectionKey)?.handle ?? null
		if (selectedHandle) selectionResolved = true
	}

	onSelectionKeyChanged: {
		selectionResolved = false
		restoreSelection()
	}
	onWindowsChanged: if (!selectionResolved && selectionKey) restoreSelection()
	Component.onCompleted: restoreSelection()
	onSettingsButtonClicked: {
		windowChoices = [{ label: qsTr("Select a window"), value: "" }].concat(windows.map(window => ({
			label: [window.title, window.app && window.app !== window.title ? window.app : ""].filter(Boolean).join(" · "),
			value: window.key,
		})))
		WindowIndex.refetchClients()
	}
	settingsFields: [
		{ key: "mode", label: qsTr("Window source"), defaultValue: "active", choices: [
			{ label: qsTr("Active window"), value: "active" },
			{ label: qsTr("Match a query"), value: "query" },
			{ label: qsTr("Pick an open window"), value: "window" },
		] },
		{ key: "query", label: qsTr("Window query"), placeholder: qsTr("Title, app, or workspace"), visible: mode === "query" },
		{ key: "windowKey", label: qsTr("Open window"), choices: windowChoices, visible: mode === "window" },
		{ key: "live", label: qsTr("Live preview"), type: "toggle", defaultValue: Config._.liveWindowPreviews },
		{ key: "showTitle", label: qsTr("Show title"), type: "toggle", defaultValue: true },
	]

	ColumnLayout {
		anchors.fill: parent

		WidgetText {
			id: title
			widget: root
			widgetPart: "title"
			Layout.fillWidth: true
			visible: !!root.target && (root.settings.showTitle ?? true)
			text: root.target?.title || root.target?.app || Config.speak(qsTr("Window preview"))
			textFormat: Text.PlainText
			elide: Text.ElideRight
		}

		QQC.AbstractButton {
			id: previewButton
			Layout.fillWidth: true
			Layout.fillHeight: true
			enabled: !!root.target?.source
			Accessible.name: qsTr("Focus %1").arg(root.target?.title || root.target?.app || qsTr("window"))
			onClicked: root.target?.source?.activate()

			background: ScreencopyView {
				captureSource: root.visible ? root.target?.source ?? null : null
				live: root.visible && (root.settings.live ?? Config._.liveWindowPreviews) === true
				constraintSize: Qt.size(previewButton.width, previewButton.height)

				WidgetText {
					widget: root
					widgetPart: "message"
					anchors.centerIn: parent
					visible: !parent.hasContent
					uiText: root.target ? qsTr("Preview unavailable") : root.emptyMessage
					width: parent.width
					wrapMode: Text.WordWrap
					horizontalAlignment: Text.AlignHCenter
				}
			}
			contentItem: Item {}
		}
	}
}
