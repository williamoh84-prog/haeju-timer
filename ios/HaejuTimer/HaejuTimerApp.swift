import SwiftUI
import AppIntents

@main
struct HaejuTimerApp: App {
    init() { _ = TimerStore.shared }   // 시작하자마자 시스템 알람 상태 동기화

    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

/// Siri·단축어: "해주의 타이머 시작"
struct HaejuShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartTimerIntent(),
                    phrases: ["\(.applicationName) 시작", "\(.applicationName) 켜줘"],
                    shortTitle: "타이머 시작",
                    systemImageName: "timer")
    }
}
