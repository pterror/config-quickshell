import QtQuick
import Quickshell

// Workspaces 1 to `count`, whether or not they exist, and then every other workspace that does.
ScriptModel {
	id: root
	required property int count
	readonly property Component _handle: WorkspaceHandle {}
	// Handles are kept, so that a workspace opening doesn't replace the others.
	readonly property var _handles: ({})

	values: {
		const existing = Array.from(Compositor.workspaces?.values ?? [])
		const numbers = existing.map(workspace => Compositor.workspaceNumber(workspace)).filter(number => number > count)
		const names = existing.filter(workspace => Compositor.workspaceNumber(workspace) < 0).map(workspace => workspace.name)
		return Array.from({ length: count }, (_, i) => i + 1)
			.concat([...new Set(numbers)].sort((a, b) => a - b)).map(number => handle(number, ""))
			.concat(names.sort().map(name => handle(-1, name)))
	}

	function handle(workspaceId, workspaceName) {
		const key = workspaceName || workspaceId
		if (!_handles[key]) _handles[key] = _handle.createObject(root, { workspaceId, workspaceName })
		return _handles[key]
	}
}
