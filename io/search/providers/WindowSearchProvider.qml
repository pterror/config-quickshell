import Quickshell
import Quickshell.Wayland
import qs.io
import qs.io.search
import "root:/library/Applications.mjs" as Applications

LauncherSearchProvider {
  settingKey: "windows"
  settingsLabel: qsTr("Open windows")
  order: 20

  function search(query: string): list<var> {
    const terms = query.toLowerCase().split(/\s+/);
    const liveWindows = ToplevelManager.toplevels.values;
    const windows = liveWindows.length > 0
      ? Array.from(liveWindows, window => ({
          appId: window.appId,
          title: window.title,
          activate: () => window?.activate(),
        }))
      : Array.from(WindowIndex.clientsData, client => ({
          appId: client.class,
          title: client.title || client.initialTitle,
          activate: () => WindowIndex.focusWindow(client.address),
        }));

    const results = [];
    for (const window of windows) {
      const app = window.appId ? DesktopEntries.byId(window.appId) : null;
      const appName = app?.name || window.appId || "";
      const title = window.title?.trim() || appName;
      const searchable = [title, appName, window.appId].join(" ").toLowerCase();
      if (!title || !terms.every(term => searchable.includes(term))) continue;

      results.push({
        icon: app?.icon || Applications.guessIcon(window.appId),
        title,
        subtitle: appName !== title ? appName : "",
        source: qsTr("Window"),
        execute: window.activate,
      });
    }
    return results;
  }
}
