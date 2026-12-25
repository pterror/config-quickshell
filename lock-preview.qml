import QtQuick
import Quickshell
import qs
import qs.widget
import qs.window

// Shows the lock screen in a regular window without locking anything, to try a toy, or to see
// whether PAM takes the password. It closes when that would have unlocked the session.
// Run it with `qs -p lock-preview.qml`.
ShellRoot {
	Component.onCompleted: Config.baseUrl = Qt.resolvedUrl(".")

	FloatingWindow {
		title: qsTr("Lock screen preview")
		implicitWidth: 1280
		implicitHeight: 720
		color: "black"
		onVisibleChanged: if (!visible) Qt.quit()

		LockScreen {
			anchors.fill: parent
			context: AuthContext {
				onUnlocked: {
					console.info("This would have unlocked the session.")
					Qt.quit()
				}
			}
		}
	}
}
