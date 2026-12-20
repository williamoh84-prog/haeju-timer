import SwiftUI
import Combine

struct ContentView: View {
    @State private var store = TimerStore.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var pickMin = 5
    @State private var pickSec = 0
    @State private var resetArmed = false      // '처음' 첫 탭 → "다시?" (3초 뒤 원복)
    @State private var isNight = TimeTheme.isNight()   // 폰 모드 무시, 시간대로만 판정

    // 색은 낮·밤 모두 밝은 라이트 팔레트. 밤엔 색 대신 딤 오버레이로만 눈부심을 줄인다.
    private let p: Palette = .light
    // 1분마다 시간대가 야간 구간에 들어갔는지 다시 확인
    private let clock = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    private let presets = [1, 3, 5, 10, 15, 30]
    private var big: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                if store.authDenied { authBanner }
                if let err = store.lastError {
                    Text(err).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(p.accent)
                }
                dialBlock
                timerCard
                situationCard
                alarmCard
                characterCard
                bellCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(p.bg.ignoresSafeArea())
        // 밤엔 밝은 화면을 살짝 덮어 눈부심만 줄인다 (색 자체는 낮과 동일)
        .overlay {
            if isNight {
                Color(hex: 0x1A1340).opacity(0.16)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(p.ink)
        // 폰의 다크/라이트와 무관하게 네이티브 컨트롤(휠·날짜 피커·토글)도 항상 밝게
        .preferredColorScheme(.light)
        .onAppear { isNight = TimeTheme.isNight(); syncPicker() }
        .onReceive(clock) { now in isNight = TimeTheme.isNight(at: now) }
        .onChange(of: store.duration) { syncPicker() }
        .onChange(of: store.phase) { resetArmed = false }
        // 타이머가 도는 동안 화면 꺼짐 방지
        .onChange(of: keepAwake, initial: true) { _, on in
            UIApplication.shared.isIdleTimerDisabled = on
        }
        .sensoryFeedback(.success, trigger: store.ringing != nil)
    }

    private var keepAwake: Bool { store.phase == .running || store.ringing != nil }

    // MARK: 상단

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("HAEJU'S LITTLE MOMENTS")
                .font(.system(size: 10, weight: .bold)).tracking(0.4).foregroundStyle(p.ink2)
            Text("해주의 타이머").font(.system(size: 28, weight: .heavy))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .padding(.horizontal, 4)
    }

    private var authBanner: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } label: {
            Label("알람 권한이 꺼져 있어요. 눌러서 설정에서 켜 주세요.", systemImage: "bell.slash.fill")
                .font(.system(size: 13, weight: .semibold))
                .padding(12).frame(maxWidth: .infinity)
                .background(p.chip, in: .rect(cornerRadius: 18))
                .foregroundStyle(p.accent)
        }
    }

    // MARK: 다이얼 + 시간

    private var dialBlock: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { tl in
            VStack(spacing: 0) {
                DialView(store: store, palette: p, isNight: isNight, skin: store.character.skin)
                    .frame(maxWidth: big ? 274 : 358)      // 다이얼 314pt (접근성 글자 크기에선 240pt)
                    .padding(.horizontal, -22)             // 폭죽 여백만큼 카드 여백 밖으로
                VStack(spacing: 2) {
                    Text(valueText(tl.date))
                        .font(.system(size: 48, weight: .heavy)).monospacedDigit()
                        .minimumScaleFactor(0.5).lineLimit(1)
                    Text(captionText).font(.system(size: 16, weight: .semibold)).foregroundStyle(p.ink2)
                }
                .padding(.top, -8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(a11yText(tl.date))
        }
    }

    private func valueText(_ now: Date) -> String {
        if store.ringing != nil { return "딩동!" }
        if store.phase != .idle { return mmss(store.remaining(at: now)) }
        return now.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    private var captionText: String {
        if store.ringing != nil { return store.ringMessage }
        switch store.phase {
        case .running: return "남은 시간"
        case .paused: return "잠깐 쉬고 있어요"
        case .idle: return "지금 시각"
        }
    }

    private func a11yText(_ now: Date) -> String {
        if store.ringing != nil { return store.ringMessage }
        switch store.phase {
        case .idle: return "지금 시각 \(now.formatted(date: .omitted, time: .shortened))"
        case .running, .paused:
            let rest = "\(spokenTime(TimeInterval(store.duration))) 중 \(spokenTime(store.remaining(at: now))) 남았어요"
            return store.phase == .paused ? rest + ", 잠깐 쉬는 중" : rest
        }
    }

    // MARK: 타이머 카드

    private var timerCard: some View {
        card {
            Text("우리의 작은 약속").font(.system(size: 16, weight: .bold))

            mainButtons

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: big ? 2 : 3), spacing: 8) {
                ForEach(presets, id: \.self) { m in presetChip(m) }
            }
            .disabled(store.phase != .idle)
            .accessibilityHint(store.phase != .idle ? "타이머가 도는 동안은 바꿀 수 없어요" : "")

            HStack(spacing: 4) {
                wheel($pickMin, unit: "분")
                wheel($pickSec, unit: "초")
            }
            .frame(height: 96)
            .disabled(store.phase != .idle)
            .opacity(store.phase != .idle ? 0.45 : 1)
            .accessibilityHint(store.phase != .idle ? "타이머가 도는 동안은 바꿀 수 없어요" : "")
            .onChange(of: pickMin) { applyPicker() }
            .onChange(of: pickSec) { applyPicker() }
        }
    }

    @ViewBuilder private var mainButtons: some View {
        let layout = big ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            mainButton
            Button(action: tapReset) {
                Text(resetArmed ? "다시?" : "처음")
                    .font(.system(size: 15, weight: .bold))
                    .frame(maxWidth: big ? .infinity : 76, minHeight: 56)
                    .background(p.chip, in: .rect(cornerRadius: 18))
                    .foregroundStyle(p.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(resetArmed ? "한 번 더 누르면 처음으로 돌아가요" : "처음으로")
        }
    }

    private var mainButton: some View {
        let ringing = store.ringing != nil
        let (title, icon, bg): (String, String, Color) = {
            if ringing { return ("확인했어요", "checkmark", p.accent) }
            switch store.phase {
            case .running: return ("잠깐 쉬어요", "pause.fill", p.pause)
            case .paused: return ("계속해요", "play.fill", p.accent)
            case .idle: return ("시작해요", "play.fill", p.accent)
            }
        }()
        let disabled = !ringing && store.phase == .idle && !store.canStart
        return Button {
            if ringing { store.acknowledge() } else { Task { await store.toggleStartPause() } }
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(bg, in: .rect(cornerRadius: 18))
                .foregroundStyle(p.onAccent)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    /// 진행 중엔 두 번 눌러야 초기화 (첫 탭 '다시?', 3초 뒤 원복). 대기에선 선택 시간 그대로.
    private func tapReset() {
        if store.phase == .idle && store.ringing == nil { syncPicker(); return }
        if resetArmed {
            resetArmed = false
            store.cancelTimer()
        } else {
            resetArmed = true
            Task {
                try? await Task.sleep(for: .seconds(3))
                resetArmed = false
            }
        }
    }

    private func presetChip(_ m: Int) -> some View {
        let on = store.duration == m * 60
        return Button { store.setDuration(m * 60) } label: {
            Text(on ? "\(m)분 ✓" : "\(m)분")
                .font(.system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(on ? p.chip : p.bg, in: .rect(cornerRadius: 18))
                .foregroundStyle(p.ink)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(m)분")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func wheel(_ value: Binding<Int>, unit: String) -> some View {
        HStack(spacing: 2) {
            Picker(unit, selection: value) {
                ForEach(0...59, id: \.self) {
                    Text(String(format: "%02d", $0)).font(.system(size: 22, weight: .bold)).tag($0)
                }
            }
            .pickerStyle(.wheel)
            .frame(minWidth: 100)
            Text(unit).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
        }
    }

    private func applyPicker() {
        let total = pickMin * 60 + pickSec
        if total != store.duration { store.setDuration(total) }
    }

    private func syncPicker() {
        pickMin = store.duration / 60
        pickSec = store.duration % 60
    }

    // MARK: 알람 카드

    private var alarmCard: some View {
        card {
            HStack {
                Text("매일 알람").font(.system(size: 16, weight: .bold))
                Spacer()
                Text("\(store.alarms.count)/\(TimerStore.maxAlarms)")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
            }
            if store.alarms.isEmpty {
                Text("아침 준비, 밥, 잠자기처럼 매일 반복할 시간을 추가해요.")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
            }
            ForEach(store.alarms) { a in
                AlarmRow(alarm: a, store: store, palette: p)
            }
            if store.alarms.count < TimerStore.maxAlarms {
                Button { store.addAlarm() } label: {
                    Label("알람 추가", systemImage: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(p.chip, in: .rect(cornerRadius: 18))
                        .foregroundStyle(p.ink)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("addAlarm")
            }
            Text("정한 시각이 되면 무음 모드에서도 종이 울려요.")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
        }
    }

    // MARK: 상황별 타이머

    private var situationCard: some View {
        card {
            Text("상황별 타이머").font(.system(size: 16, weight: .bold))
            ForEach(Situation.all) { s in
                SituationRow(s: s, store: store, palette: p)
            }
            Text("누르면 그 시간만큼 재고, 끝나면 특별한 종료음으로 알려 줘요. 옆 버튼으로 시간을 바꿀 수 있어요.")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
        }
    }

    // MARK: 캐릭터 고르기

    private var characterCard: some View {
        card {
            Text("캐릭터").font(.system(size: 16, weight: .bold))
            HStack(spacing: 10) {
                ForEach(MascotChar.allCases) { ch in
                    let on = store.character == ch
                    Button { store.setCharacter(ch) } label: {
                        VStack(spacing: 4) {
                            MascotView(skin: ch.skin, mood: .smile).frame(width: 46, height: 46)
                            Text(ch.title).font(.system(size: 12, weight: .bold)).foregroundStyle(p.ink2)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(on ? p.chip : p.bg, in: .rect(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ch.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    // MARK: 벨소리 고르기

    private var bellCard: some View {
        card {
            Text("벨소리").font(.system(size: 16, weight: .bold))
            ForEach(BellSound.allCases) { b in
                let on = store.bell == b
                Button {
                    Task { await store.setBell(b) }
                    AudioPreview.play(b.file)      // 고르면 바로 들려 줌
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18)).foregroundStyle(on ? p.accent : p.ink2)
                        Text(b.title).font(.system(size: 15, weight: .bold))
                        Spacer()
                        Image(systemName: "speaker.wave.2.fill").font(.system(size: 14)).foregroundStyle(p.ink2)
                    }
                    .padding(.horizontal, 12).frame(minHeight: 48)
                    .frame(maxWidth: .infinity)
                    .background(on ? p.chip : p.bg, in: .rect(cornerRadius: 18))
                    .foregroundStyle(p.ink)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(b.title)\(on ? ", 선택됨" : "")")
            }
            Text("타이머와 매일 알람에 쓰는 소리예요. 상황별 종료음은 상황마다 정해져 있어요.")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink2)
        }
    }

    /// 메인 카드: 반경 28, 내부 여백 16~20, 그림자 없음
    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) { content() }
            .padding(.horizontal, 16).padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(p.surface, in: .rect(cornerRadius: 28))
    }
}

/// 매일 알람 한 줄: 캐릭터·이름·켜짐 / 시각·캐릭터선택·삭제
private struct AlarmRow: View {
    let alarm: DailyAlarm
    let store: TimerStore
    let palette: Palette

    @State private var name: String
    @State private var time: Date
    @FocusState private var nameFocused: Bool

    private let moods: [(MascotMood, String)] = [(.cheer, "신나요"), (.smile, "방긋"), (.sleep, "쿨쿨")]

    init(alarm: DailyAlarm, store: TimerStore, palette: Palette) {
        self.alarm = alarm
        self.store = store
        self.palette = palette
        _name = State(initialValue: alarm.name)
        _time = State(initialValue: Calendar.current.date(
            bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: .now) ?? .now)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                MascotView(skin: store.character.skin, mood: alarm.mood).frame(width: 34, height: 34)
                TextField("이름", text: $name)
                    .font(.system(size: 15, weight: .bold))
                    .textFieldStyle(.plain)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit { commitName() }
                Toggle("", isOn: Binding(
                    get: { alarm.on },
                    set: { on in Task { await store.setAlarm(alarm.id, on: on) } }))
                    .labelsHidden().tint(palette.accent)
            }
            .onChange(of: nameFocused) { _, focused in if !focused { commitName() } }

            HStack(spacing: 8) {
                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .onChange(of: time) { _, t in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: t)
                        Task { await store.updateAlarm(alarm.id, hour: c.hour, minute: c.minute) }
                    }
                Spacer()
                Button(role: .destructive) { store.deleteAlarm(alarm.id) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 44, height: 36)
                        .foregroundStyle(palette.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(alarm.name) 알람 삭제")
                .accessibilityIdentifier("deleteAlarm")
            }

            Picker("캐릭터", selection: Binding(
                get: { alarm.mood },
                set: { m in Task { await store.updateAlarm(alarm.id, mood: m) } })) {
                ForEach(moods, id: \.0) { Text($0.1).tag($0.0) }
            }
            .pickerStyle(.segmented)
        }
        .padding(12)
        .background(palette.bg, in: .rect(cornerRadius: 18))
    }

    private func commitName() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let final = trimmed.isEmpty ? "알람" : trimmed
        if final != name { name = final }
        if final != alarm.name { Task { await store.updateAlarm(alarm.id, name: final) } }
    }
}

/// 상황별 타이머 한 줄: 누르면 시작, 옆 버튼으로 시간(분·초) 조절
private struct SituationRow: View {
    let s: Situation
    let store: TimerStore
    let palette: Palette

    @State private var editing = false
    @State private var mins: Int
    @State private var secs: Int

    init(s: Situation, store: TimerStore, palette: Palette) {
        self.s = s
        self.store = store
        self.palette = palette
        let total = store.seconds(for: s)
        _mins = State(initialValue: total / 60)
        _secs = State(initialValue: total % 60)
    }

    private var busy: Bool { store.phase != .idle || store.ringing != nil }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button { Task { await store.startSituation(s) } } label: {
                    HStack(spacing: 10) {
                        Text(s.emoji).font(.system(size: 26))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.name).font(.system(size: 15, weight: .bold))
                            Text(timeLabel(store.seconds(for: s)))
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(palette.ink2)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(palette.accent)
                    }
                    .padding(.horizontal, 12).frame(minHeight: 56)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.bg, in: .rect(cornerRadius: 18))
                    .foregroundStyle(palette.ink)
                }
                .buttonStyle(.plain)
                .disabled(busy).opacity(busy ? 0.45 : 1)
                .accessibilityLabel("\(s.name) \(timeLabel(store.seconds(for: s))) 타이머 시작")

                Button { editing.toggle() } label: {
                    Image(systemName: editing ? "chevron.up" : "slider.horizontal.3")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 48, height: 56)
                        .background(editing ? palette.chip : palette.bg, in: .rect(cornerRadius: 18))
                        .foregroundStyle(palette.ink2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(s.name) 시간 설정")
            }
            if editing {
                HStack(spacing: 4) {
                    wheel($mins, unit: "분")
                    wheel($secs, unit: "초")
                }
                .frame(height: 96)
                .onChange(of: mins) { applyTime() }
                .onChange(of: secs) { applyTime() }
            }
        }
    }

    private func applyTime() {
        let total = mins * 60 + secs
        if total >= 5 { store.setSituationSeconds(s.id, total) }
    }

    private func wheel(_ value: Binding<Int>, unit: String) -> some View {
        HStack(spacing: 2) {
            Picker(unit, selection: value) {
                ForEach(0...59, id: \.self) {
                    Text(String(format: "%02d", $0)).font(.system(size: 22, weight: .bold)).tag($0)
                }
            }
            .pickerStyle(.wheel).frame(minWidth: 100)
            Text(unit).font(.system(size: 13, weight: .semibold)).foregroundStyle(palette.ink2)
        }
    }
}
