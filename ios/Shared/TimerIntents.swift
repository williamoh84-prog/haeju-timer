import AppIntents
import AlarmKit

// LiveActivityIntent 는 위젯/잠금화면에서 눌러도 앱 프로세스에서 실행됨.
// 상태 동기화는 앱의 TimerStore 가 AlarmManager.alarmUpdates 로 받아서 처리.

struct PauseTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "타이머 잠깐 멈춤"
    static var isDiscoverable: Bool = false

    @Parameter(title: "alarmID") var alarmID: String
    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.pause(id: id) }
        return .result()
    }
}

struct ResumeTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "타이머 계속"
    static var isDiscoverable: Bool = false

    @Parameter(title: "alarmID") var alarmID: String
    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.resume(id: id) }
        return .result()
    }
}

struct StopAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "알람 끄기"
    static var isDiscoverable: Bool = false

    @Parameter(title: "alarmID") var alarmID: String
    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.stop(id: id) }
        return .result()
    }
}

struct CancelTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "타이머 그만"
    static var isDiscoverable: Bool = false

    @Parameter(title: "alarmID") var alarmID: String
    init(alarmID: String) { self.alarmID = alarmID }
    init() { self.alarmID = "" }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: alarmID) { try AlarmManager.shared.cancel(id: id) }
        return .result()
    }
}

/// 홈 화면 위젯 버튼·Siri·단축어에서 바로 시작.
/// 이미 타이머가 돌고 있으면 덮어쓰지 않고 앱을 열어 현재 타이머를 보여 줌 (디자인 가정).
struct StartTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "해주 타이머 시작"
    static var description = IntentDescription("정한 분만큼 타이머를 바로 시작해요.")
    // iOS 26: 평소엔 백그라운드 실행, 필요할 때만 앱을 앞으로
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @Parameter(title: "분", default: 5) var minutes: Int
    init() {}
    init(minutes: Int) { self.minutes = minutes }

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        let started = try await TimerStore.shared.startFromIntent(minutes: minutes)
        if !started { try await continueInForeground(alwaysConfirm: false) }
        #endif
        return .result()
    }
}
