import QtQuick
import Quickshell

// The widgets of the types in Config.widgetRegistry. What a widget is created from decides when its
// bindings stop during a hot reload: if it were Config, they would still run without the shell and warn.
Scope {
	readonly property var byType: ({
		WidgetPaletteWidget: widgetPaletteWidget,
		ClockDashboardWidget: clockDashboardWidget,
		CalendarWidget: calendarWidget,
		EventsWidget: eventsWidget,
		NotificationsWidget: notificationsWidget,
		NotesWidget: notesWidget,
		LauncherWidget: launcherWidget,
		CalculatorWidget: calculatorWidget,
		StopwatchWidget: stopwatchWidget,
		TimerWidget: timerWidget,
		TrayWidget: trayWidget,
		ActiveWindowWidget: activeWindowWidget,
		WindowPreviewWidget: windowPreviewWidget,
		WorkspacePreviewWidget: workspacesWidget,
		WorkspaceSwitcherWidget: workspacesWidget,
		MediaWidget: mediaWidget,
		AudioWidget: audioWidget,
		SystemMonitorWidget: systemMonitorWidget,
		ControlWidget: controlWidget,
	})

	Component { id: widgetPaletteWidget; WidgetPaletteWidget {} }
	Component { id: clockDashboardWidget; ClockDashboardWidget {} }
	Component { id: calendarWidget; CalendarWidget {} }
	Component { id: eventsWidget; EventsWidget {} }
	Component { id: notificationsWidget; NotificationsWidget {} }
	Component { id: notesWidget; NotesWidget {} }
	Component { id: launcherWidget; LauncherWidget {} }
	Component { id: calculatorWidget; CalculatorWidget {} }
	Component { id: stopwatchWidget; StopwatchWidget {} }
	Component { id: timerWidget; TimerWidget {} }
	Component { id: trayWidget; TrayWidget {} }
	Component { id: activeWindowWidget; ActiveWindowWidget {} }
	Component { id: windowPreviewWidget; WindowPreviewWidget {} }
	Component { id: workspacesWidget; WorkspacesWidget {} }
	Component { id: mediaWidget; MediaWidget {} }
	Component { id: audioWidget; AudioWidget {} }
	Component { id: systemMonitorWidget; SystemMonitorWidget {} }
	Component { id: controlWidget; ControlWidget {} }
}
