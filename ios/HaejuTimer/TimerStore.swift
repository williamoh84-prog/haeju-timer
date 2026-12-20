import SwiftUI
import AlarmKit
import ActivityKit
import Observation

/// 매일 반복 알람 한 개 (이름·시각·캐릭터). AlarmKit 등록 id는 켜져 있을 때만 들고 있다.
struct DailyAlarm: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var hour: Int
    var minute: Int
    var mood: MascotMood
    var on: Bool = false
    var alarmID: UUID? = nil
}

/// 타이머·알람 상태. 실제 시간 관리와 소리는 AlarmKit(시스템)이 맡고,
/// 여기서는 화면 표시용 상태만 들고 alarmUpdates 로 동기화한다.
@MainActor
@Observable
final class TimerStore {
    static let shared = TimerStore()
    static let maxAlarms = 5

    enum Phase: String { case idle, running, paused }
    enum Ring { case timer, clock }

    // 타이머
    private(set) var duration: Int = 300            // 초
    private(set) var phase: Phase = .idle
    private(set) var endAt: Date?
    private(set) var pausedRemaining: TimeInterval = 0
    private var timerID: UUID?

    // 매일 반복 알람 (여러 개, 최대 5)
    private(set) var alarms: [DailyAlarm] = []

    // 울림 / 연출
    private(set) var ringing: Ring?
    private(set) var ringingAlarmID: UUID?          // 울리는 매일 알람 (이름 표시용)
    private(set) var burstStart: Date?
    private(set) var authDenied = false
    private(set) var lastError: String?

    // 사용자 선택
    private(set) var bell: BellSound = .sparkle      // 일반 벨 (타이머·매일 알람)
    private(set) var character: MascotChar = .pink   // 캐릭터

    // 지금 도는 타이머의 종료 멘트·종료음 (일반/상황별 공용)
    private(set) var timerEndMessage = "해주야, 다 했어요!"
    private var timerSoundFile = BellSound.sparkle.file
    private var timerRunningTitle = "해주 타이머"

    private let manager = AlarmManager.shared
    private let defaults = UserDefaults.standard

    private init() {
        load()
        if let alarms = try? manager.alarms { apply(alarms) }
        Task { [weak self] in
            guard let self else { return }
            for await alarms in self.manager.alarmUpdates { self.apply(alarms) }
        }
    }

    // MARK: 표시용

    func remaining(at t: Date) -> TimeInterval {
        switch phase {
        case .running: return max(0, (endAt ?? t).timeIntervalSince(t))
        case .paused: return pausedRemaining
        case .idle: return ringing == .timer ? 0 : TimeInterval(duration)
        }
    }

    /// 다이얼 부채꼴 비율 (1 → 0)
    func fraction(at t: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, remaining(at: t) / Double(duration)))
    }

    // MARK: 타이머 조작

    /// 0~59분 59초. 0초는 저장은 되지만 시작 불가(디자인 명세).
    func setDuration(_ seconds: Int) {
        guard phase == .idle else { return }   // 진행 중 편집 잠금
        duration = min(59 * 60 + 59, max(0, seconds))
        save()
    }

    var canStart: Bool { duration > 0 }

    func toggleStartPause() async {
        switch phase {
        case .running: pause()
        case .paused: resume()
        case .idle: if canStart {
            await start(seconds: TimeInterval(duration),
                        message: "해주야, 다 했어요!", soundFile: bell.file, runningTitle: "해주 타이머")
        }
        }
    }

    // 상황별 사용자 설정 시간 (없으면 카탈로그 기본값)
    private(set) var situationSeconds: [String: Int] = [:]

    func seconds(for s: Situation) -> Int { situationSeconds[s.id] ?? s.seconds }

    /// 상황별 시간 조절 (5초 ~ 59분 59초)
    func setSituationSeconds(_ id: String, _ sec: Int) {
        situationSeconds[id] = min(59 * 60 + 59, max(5, sec))
        save()
    }

    /// 상황별 타이머 시작 (양치·식사 등). 설정된 시간·전용 종료 멘트·종료음을 쓴다.
    func startSituation(_ s: Situation) async {
        guard phase == .idle, ringing == nil else { return }
        setDuration(seconds(for: s))
        await start(seconds: TimeInterval(duration),
                    message: s.endMessage, soundFile: s.soundFile, runningTitle: s.runningTitle)
    }

    /// 위젯·Siri 시작. 이미 타이머가 있으면 덮어쓰지 않고 false (→ 앱을 열어 현재 타이머 보여 줌)
    func startFromIntent(minutes: Int) async throws -> Bool {
        guard phase == .idle else { return false }
        setDuration(minutes * 60)
        await start(seconds: TimeInterval(duration),
                    message: "해주야, 다 했어요!", soundFile: bell.file, runningTitle: "해주 타이머")
        if let lastError { throw NSError(domain: "HaejuTimer", code: 1, userInfo: [NSLocalizedDescriptionKey: lastError]) }
        return true
    }

    private func start(seconds: TimeInterval, message: String, soundFile: String, runningTitle: String) async {
        acknowledge()
        lastError = nil
        guard await authorize() else { return }
        if let old = timerID { try? manager.cancel(id: old) }

        let id = UUID()
        let presentation = AlarmPresentation(
            alert: .init(title: LocalizedStringResource(stringLiteral: message),
                         stopButton: AlarmButton(text: "확인했어요", textColor: .white, systemImageName: "checkmark.circle.fill")),
            countdown: .init(title: LocalizedStringResource(stringLiteral: runningTitle),
                             pauseButton: AlarmButton(text: "잠깐 쉬어요", textColor: .white, systemImageName: "pause.fill")),
            paused: .init(title: "잠깐 쉬고 있어요",
                          resumeButton: AlarmButton(text: "계속해요", textColor: .white, systemImageName: "play.fill")))
        let attributes = AlarmAttributes<HaejuMetadata>(
            presentation: presentation,
            metadata: HaejuMetadata(kind: .timer, totalSeconds: duration),
            tintColor: Palette.light.accent)
        let config = AlarmManager.AlarmConfiguration<HaejuMetadata>(
            countdownDuration: Alarm.CountdownDuration(preAlert: seconds, postAlert: nil),
            schedule: nil,
            attributes: attributes,
            stopIntent: StopAlarmIntent(alarmID: id.uuidString),
            secondaryIntent: nil,
            sound: .named(soundFile))
        do {
            _ = try await manager.schedule(id: id, configuration: config)
            timerID = id
            endAt = .now.addingTimeInterval(seconds)
            phase = .running
            timerEndMessage = message
            timerSoundFile = soundFile
            timerRunningTitle = runningTitle
            save()
        } catch {
            lastError = "타이머를 시작하지 못했어요: \(error.localizedDescription)"
        }
    }

    private func pause() {
        guard let id = timerID else { return }
        do {
            try manager.pause(id: id)
            pausedRemaining = max(0, endAt?.timeIntervalSinceNow ?? 0)
            phase = .paused
            save()
        } catch { lastError = "멈추지 못했어요: \(error.localizedDescription)" }
    }

    private func resume() {
        guard let id = timerID else { return }
        do {
            try manager.resume(id: id)
            endAt = .now.addingTimeInterval(pausedRemaining)
            phase = .running
            save()
        } catch { lastError = "다시 시작하지 못했어요: \(error.localizedDescription)" }
    }

    /// "처음" 버튼: 멈추고 설정 시간으로 되돌림 (진행 중 두 번 누르기 확인은 화면에서 처리)
    func cancelTimer() {
        if let id = timerID { try? manager.cancel(id: id) }
        timerID = nil
        endAt = nil
        phase = .idle
        if ringing == .timer { ringing = nil }
        save()
    }

    /// "확인했어요": 울리는 알람 끄기
    func acknowledge() {
        switch ringing {
        case .timer: if let id = timerID { try? manager.stop(id: id) }; timerID = nil
        case .clock:
            if let aid = ringingAlarmID.flatMap({ rid in alarms.first(where: { $0.id == rid })?.alarmID }) {
                try? manager.stop(id: aid)   // 매일 반복이라 다음 날 몫은 시스템이 유지
            }
            ringingAlarmID = nil
        case nil: break
        }
        ringing = nil
        save()
    }

    // MARK: 매일 알람 (여러 개)

    /// 새 알람 추가 (최대 5). 개수에 따라 아침/밥/잠자기 예시로 채워 준다.
    func addAlarm() {
        guard alarms.count < Self.maxAlarms else { return }
        let seed: DailyAlarm
        switch alarms.count {
        case 0: seed = DailyAlarm(name: "아침 준비", hour: 7, minute: 0, mood: .cheer)
        case 1: seed = DailyAlarm(name: "밥 먹기", hour: 12, minute: 0, mood: .smile)
        case 2: seed = DailyAlarm(name: "잠자기", hour: 21, minute: 0, mood: .sleep)
        default: seed = DailyAlarm(name: "새 알람", hour: 8, minute: 0, mood: .smile)
        }
        alarms.append(seed)
        save()
    }

    func deleteAlarm(_ id: UUID) {
        guard let i = alarms.firstIndex(where: { $0.id == id }) else { return }
        if let aid = alarms[i].alarmID { try? manager.cancel(id: aid) }
        if ringingAlarmID == id { ringingAlarmID = nil; if ringing == .clock { ringing = nil } }
        alarms.remove(at: i)
        save()
    }

    /// 켜기/끄기
    func setAlarm(_ id: UUID, on: Bool) async {
        guard let i = alarms.firstIndex(where: { $0.id == id }) else { return }
        if let aid = alarms[i].alarmID { try? manager.cancel(id: aid); alarms[i].alarmID = nil }
        alarms[i].on = on
        if on {
            if let newID = await schedule(alarms[i]) { alarms[i].alarmID = newID }
            else { alarms[i].on = false }
        }
        save()
    }

    /// 이름·시각·캐릭터 수정. 켜져 있으면 새 설정으로 다시 등록.
    func updateAlarm(_ id: UUID, name: String? = nil, hour: Int? = nil, minute: Int? = nil, mood: MascotMood? = nil) async {
        guard let i = alarms.firstIndex(where: { $0.id == id }) else { return }
        if let name { alarms[i].name = name }
        if let hour { alarms[i].hour = hour }
        if let minute { alarms[i].minute = minute }
        if let mood { alarms[i].mood = mood }
        if alarms[i].on {
            if let aid = alarms[i].alarmID { try? manager.cancel(id: aid) }
            alarms[i].alarmID = await schedule(alarms[i])
            if alarms[i].alarmID == nil { alarms[i].on = false }
        }
        save()
    }

    /// 매일 반복 알람 한 개를 시스템에 등록하고 등록 id를 돌려준다.
    private func schedule(_ alarm: DailyAlarm) async -> UUID? {
        guard await authorize() else { return nil }
        let everyDay: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        let schedule = Alarm.Schedule.relative(.init(
            time: .init(hour: alarm.hour, minute: alarm.minute),
            repeats: .weekly(everyDay)))
        let id = UUID()
        let attributes = AlarmAttributes<HaejuMetadata>(
            presentation: AlarmPresentation(alert: .init(
                title: "해주야, \(alarm.name) 시간이에요!",
                stopButton: AlarmButton(text: "확인했어요", textColor: .white, systemImageName: "checkmark.circle.fill"))),
            metadata: HaejuMetadata(kind: .clock, totalSeconds: 0),
            tintColor: Palette.light.pause)
        let config = AlarmManager.AlarmConfiguration<HaejuMetadata>(
            countdownDuration: nil,
            schedule: schedule,
            attributes: attributes,
            stopIntent: StopAlarmIntent(alarmID: id.uuidString),
            secondaryIntent: nil,
            sound: .named(bell.file))
        do {
            _ = try await manager.schedule(id: id, configuration: config)
            return id
        } catch {
            lastError = "알람을 맞추지 못했어요: \(error.localizedDescription)"
            return nil
        }
    }

    // MARK: 벨소리 · 캐릭터 선택

    func setCharacter(_ c: MascotChar) {
        character = c
        save()
    }

    /// 벨 변경 → 켜져 있는 매일 알람은 새 벨로 다시 등록
    func setBell(_ b: BellSound) async {
        bell = b
        for a in alarms where a.on {
            guard let i = alarms.firstIndex(where: { $0.id == a.id }) else { continue }
            if let aid = alarms[i].alarmID { try? manager.cancel(id: aid) }
            alarms[i].alarmID = await schedule(alarms[i])
            if alarms[i].alarmID == nil { alarms[i].on = false }
        }
        save()
    }

    // MARK: 권한

    private func authorize() async -> Bool {
        switch manager.authorizationState {
        case .authorized:
            authDenied = false
            return true
        case .notDetermined:
            let ok = (try? await manager.requestAuthorization()) == .authorized
            authDenied = !ok
            return ok
        default:
            authDenied = true
            return false
        }
    }

    // MARK: 시스템 상태 동기화 (잠금화면에서 누른 버튼 반영)

    private func apply(_ system: [Alarm]) {
        if let id = timerID {
            if let a = system.first(where: { $0.id == id }) {
                switch a.state {
                case .countdown:
                    if phase == .paused {
                        endAt = .now.addingTimeInterval(pausedRemaining)
                        phase = .running
                    }
                case .paused:
                    if phase == .running {
                        pausedRemaining = max(0, endAt?.timeIntervalSinceNow ?? 0)
                        phase = .paused
                    }
                case .alerting:
                    phase = .idle
                    endAt = nil
                    startRing(.timer)
                default:
                    break
                }
            } else {
                // 시스템에서 사라짐 = 잠금화면에서 껐거나 앱이 꺼진 사이 끝남
                timerID = nil
                endAt = nil
                phase = .idle
                if ringing == .timer { ringing = nil }
            }
        }

        // 매일 알람들: 울리는 것 찾기 + 시스템에서 사라진 것 반영
        var alerting: UUID?
        for i in alarms.indices {
            guard let aid = alarms[i].alarmID else { continue }
            if let a = system.first(where: { $0.id == aid }) {
                if a.state == .alerting { alerting = alarms[i].id }
            } else {
                alarms[i].alarmID = nil
                alarms[i].on = false
            }
        }
        if let alerting {
            ringingAlarmID = alerting
            startRing(.clock)
        } else if ringing == .clock {
            ringing = nil
            ringingAlarmID = nil
        }
        save()
    }

    private func startRing(_ kind: Ring) {
        guard ringing != kind else { return }
        ringing = kind
        burstStart = .now
    }

    var ringMessage: String {
        guard ringing == .clock else { return timerEndMessage }   // 상황별이면 "양치 끝~" 등
        let name = ringingAlarmID.flatMap { rid in alarms.first(where: { $0.id == rid })?.name }
        return "해주야, \(name ?? "약속한 시간")이에요!"
    }

    // MARK: 저장

    private enum K {
        static let duration = "duration", phase = "phase", endAt = "endAt", paused = "pausedRemaining"
        static let timerID = "timerID", alarms = "alarmsV2"
        static let bell = "bell", character = "character", situations = "situationSeconds"
        static let tMsg = "timerEndMessage", tSound = "timerSoundFile", tTitle = "timerRunningTitle"
        // v1.0 단일 알람 키 (목록으로 1회 이전할 때만 읽음)
        static let clockOn = "clockOn", clockTime = "clockTime", clockID = "clockID"
    }

    private func save() {
        defaults.set(duration, forKey: K.duration)
        defaults.set(phase.rawValue, forKey: K.phase)
        defaults.set(endAt, forKey: K.endAt)
        defaults.set(pausedRemaining, forKey: K.paused)
        defaults.set(timerID?.uuidString, forKey: K.timerID)
        if let data = try? JSONEncoder().encode(alarms) { defaults.set(data, forKey: K.alarms) }
        defaults.set(bell.rawValue, forKey: K.bell)
        defaults.set(character.rawValue, forKey: K.character)
        if let d = try? JSONEncoder().encode(situationSeconds) { defaults.set(d, forKey: K.situations) }
        defaults.set(timerEndMessage, forKey: K.tMsg)
        defaults.set(timerSoundFile, forKey: K.tSound)
        defaults.set(timerRunningTitle, forKey: K.tTitle)
    }

    private func load() {
        let d = defaults.integer(forKey: K.duration)
        if d > 0 { duration = d }
        phase = Phase(rawValue: defaults.string(forKey: K.phase) ?? "") ?? .idle
        endAt = defaults.object(forKey: K.endAt) as? Date
        pausedRemaining = defaults.double(forKey: K.paused)
        timerID = defaults.string(forKey: K.timerID).flatMap(UUID.init(uuidString:))
        bell = BellSound(rawValue: defaults.string(forKey: K.bell) ?? "") ?? .sparkle
        character = MascotChar(rawValue: defaults.string(forKey: K.character) ?? "") ?? .pink
        if let d = defaults.data(forKey: K.situations),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: d) {
            situationSeconds = decoded
        }
        timerEndMessage = defaults.string(forKey: K.tMsg) ?? timerEndMessage
        timerSoundFile = defaults.string(forKey: K.tSound) ?? timerSoundFile
        timerRunningTitle = defaults.string(forKey: K.tTitle) ?? timerRunningTitle
        if let data = defaults.data(forKey: K.alarms),
           let decoded = try? JSONDecoder().decode([DailyAlarm].self, from: data) {
            alarms = decoded
        } else if let t = defaults.object(forKey: K.clockTime) as? Date {
            // v1.0 단일 알람 → 목록으로 1회 이전
            let c = Calendar.current.dateComponents([.hour, .minute], from: t)
            alarms = [DailyAlarm(name: "매일 알람", hour: c.hour ?? 20, minute: c.minute ?? 0,
                                 mood: .smile, on: defaults.bool(forKey: K.clockOn),
                                 alarmID: defaults.string(forKey: K.clockID).flatMap(UUID.init(uuidString:)))]
        }
        if timerID == nil { phase = .idle }
    }
}
