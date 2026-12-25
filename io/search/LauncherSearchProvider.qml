import QtQuick
import qs

QtObject {
	required property string settingKey
	required property string settingsLabel
	property int order: 200
	// SearchProviders adds this to the launcher settings.
	property bool enabledByDefault: true
	property bool showOnEmpty: false
	property bool exclusive: false
	property list<string> queryPrefixes: []
	property list<string> browsePrefixes: []
	property bool scopedOnly: false
	property string scopeLabel: ""
	property bool pending: false
	property bool failed: false
	property bool available: true
	readonly property bool enabled: available && Config.launcher[settingKey] === true
}
