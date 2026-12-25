import QtQuick
import qs

// Base of the launcher's search providers. SearchProviders loads every *SearchProvider.qml file in
// providers/, and the settings window shows a switch for each. A provider sets `settingKey` and
// `settingsLabel`, and implements search(query), which returns its results.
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
