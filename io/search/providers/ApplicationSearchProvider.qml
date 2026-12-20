import Quickshell
import qs
import qs.io.search
import "root:/library/Strings.mjs" as Strings

LauncherSearchProvider {
  settingKey: "applications"
  settingsLabel: qsTr("Applications")
  order: 10
  showOnEmpty: true

  function search(query: string): list<var> {
    const regexes = Strings.regExpEscape(query).split(" ").map(term => new RegExp(term, "i"));
    const isMatch = s => regexes.every(regex => regex.test(s));
    return DesktopEntries.applications.values
      .filter(app => isMatch(app.name) || isMatch(app.genericName) || isMatch(app.comment))
      .map(app => ({
        icon: app.icon,
        title: app.name,
        subtitle: app.comment,
        source: qsTr("Application"),
        execute: () => {
          if (app.runInTerminal) {
            Quickshell.execDetached({
              command: [Config._.terminal, "-e", ...app.command],
              workingDirectory: app.workingDirectory,
            });
          } else {
            app.execute();
          }
        },
      }));
  }
}
