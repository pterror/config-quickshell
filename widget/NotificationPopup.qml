import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import qs.io
import qs.component
import qs
import "../library/NotificationText.mjs" as NotificationText

// A live notification. Clicking it runs its default action, if it has one.
Rectangle {
	id: root

	required property Notification notification
	readonly property var theme: Config._.style
	readonly property var defaultAction: NotificationStore.defaultAction(notification)
	readonly property list<var> buttons: Array.from(notification.actions)
		.filter(action => action.identifier !== "default" && NotificationText.singleLine(action.text, 60)).slice(0, 8)
	readonly property string icon: NotificationStore.iconOf(notification)
	// The user is writing a reply. What they typed is kept if they leave it.
	property bool replying: false
	readonly property bool canReply: notification.hasInlineReply && !replying
	// The window has to accept the keyboard focus, already when the reply button is clicked.
	readonly property bool wantsKeyboard: enabled && (replying || replyButton.hovered)

	function openReply() {
		replying = true
		reply.forceActiveFocus()
	}

	function sendReply() {
		if (!reply.text.trim()) return
		replying = false
		notification.sendInlineReply(reply.text)
		reply.clear()
	}

	// Keeps the notification while the popup fades out.
	RetainableLock {
		object: root.notification
		locked: true
	}

	Connections {
		target: root.notification
		function onClosed() {
			root.replying = false
			root.enabled = false
		}
		function onHasInlineReplyChanged() { if (!root.notification.hasInlineReply) root.replying = false }
	}

	implicitWidth: theme.notification.width
	implicitHeight: content.implicitHeight + 2 * content.anchors.margins
	radius: theme.panel.radius
	color: theme.notification.bg
	border.width: theme.widget.border
	border.color: notification.urgency === NotificationUrgency.Critical
		? theme.notification.criticalOutline : theme.notification.outline
	clip: true

	MouseArea {
		anchors.fill: parent
		cursorShape: root.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
		onClicked: root.defaultAction?.invoke()
	}

	ColumnLayout {
		id: content
		anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.theme.panel.margins * 1.5 }
		spacing: root.theme.panel.margins

		RowLayout {
			Layout.fillWidth: true
			spacing: root.theme.widget.margins * 2

			NotificationIcon {
				size: root.theme.trayStatus.iconSize
				source: root.icon
			}

			Text {
				Layout.fillWidth: true
				text: NotificationStore.nameOf(root.notification)
				textFormat: Text.PlainText
				elide: Text.ElideRight
				font.pointSize: root.theme.widget.fontSize - 2
			}

			HoverIcon {
				Layout.preferredWidth: size
				Layout.preferredHeight: size
				source: Config.iconUrl("flat/close.svg")
				size: 22
				maxSize: 12
				Accessible.name: qsTr("Dismiss")
				onClicked: root.notification.dismiss()
			}
		}

		RowLayout {
			Layout.fillWidth: true
			spacing: root.theme.panel.margins * 1.5

			NotificationIcon {
				Layout.alignment: Qt.AlignVCenter
				size: root.theme.notification.imageSize
				source: NotificationStore.imageOf(root.notification)
			}

			ColumnLayout {
				Layout.fillWidth: true
				Layout.alignment: Qt.AlignVCenter
				spacing: root.theme.widget.margins / 2

				Text {
					Layout.fillWidth: true
					visible: text !== ""
					text: NotificationStore.summaryOf(root.notification)
					textFormat: Text.PlainText
					font.bold: true
					wrapMode: Text.Wrap
					maximumLineCount: 2
					elide: Text.ElideRight
				}

				NotificationBody {
					Layout.fillWidth: true
					visible: text !== ""
					body: NotificationStore.bodyOf(root.notification)
					maximumLineCount: 6
				}
			}
		}

		Flow {
			id: actions
			Layout.fillWidth: true
			visible: root.buttons.length > 0 || root.canReply
			spacing: root.theme.widget.margins

			PanelButton {
				id: replyButton
				visible: root.canReply
				text: qsTr("Reply")
				onClicked: root.openReply()
			}

			Repeater {
				model: root.buttons

				PanelButton {
					required property var modelData
					width: Math.min(implicitWidth, actions.width)
					styleLabel: false
					text: NotificationText.singleLine(modelData.text, 60)
					onClicked: modelData.invoke()
				}
			}
		}

		RowLayout {
			Layout.fillWidth: true
			visible: root.replying
			spacing: root.theme.widget.margins

			LauncherField {
				id: reply
				Layout.fillWidth: true
				// The field draws this as rich text if it looks like it, which could load remote images.
				placeholderText: NotificationText.singleLine(root.notification.inlineReplyPlaceholder, 60).replace(/</g, "")
					|| Config.speak(qsTr("Reply"))
				onAccepted: root.sendReply()
				Keys.onEscapePressed: root.replying = false
			}

			PanelButton {
				text: qsTr("Send")
				enabled: reply.text.trim() !== ""
				onClicked: root.sendReply()
			}
		}
	}
}
