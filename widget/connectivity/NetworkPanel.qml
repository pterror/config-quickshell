import QtQuick
import Quickshell.Networking
import qs
import qs.component

Item {
	id: root
	implicitWidth: 452
	implicitHeight: 500

	readonly property bool managed: Networking.backend === NetworkBackendType.NetworkManager

	Component {
		id: wifi
		WifiPanel { active: root.visible && (!root.managed || tabs.item?.currentIndex === 0) }
	}

	Component {
		id: profiles
		ProfilesPanel { active: root.visible && tabs.item?.currentIndex === 1 }
	}

	Loader {
		id: tabs
		anchors.fill: parent
		anchors.margins: Config._.style.panel.margins
		sourceComponent: root.managed ? tabbedView : wifi
	}

	Component {
		id: tabbedView

		TabbedView {
			tabs: [
				{ label: qsTr("Wi-Fi"), component: wifi },
				{ label: qsTr("Profiles"), component: profiles },
			]
		}
	}
}
