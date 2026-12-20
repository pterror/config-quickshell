import Quickshell
import qs.io.search
import "root:/library/Calculator.mjs" as Calculator

LauncherSearchProvider {
  settingKey: "calculator"
  settingsLabel: qsTr("Calculator")
  order: 70

  function search(query: string): list<var> {
    const result = Calculator.calculate(query);
    if (result === undefined) {
      return [];
    }
    const title = String(result);
    const suggestion = {
      icon: "calculator",
      title,
      subtitle: qsTr("Press Enter to copy"),
      source: qsTr("Calculator"),
      execute: () => { Quickshell.clipboardText = title; },
    };
    return [suggestion];
  }
}
