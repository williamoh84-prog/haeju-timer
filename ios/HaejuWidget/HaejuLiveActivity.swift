import SwiftUI
import WidgetKit
import ActivityKit
import AlarmKit
import AppIntents

/// 잠금화면 / 다이내믹 아일랜드 (디자인 명세 §5 시스템 표면).
/// AlarmKit 카운트다운 중에는 시스템이 숫자를 줄여 주므로 앱이 갱신할 필요 없음.
struct HaejuLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<HaejuMetadata>.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(Color(light: 0xFFFFFF, dark: 0x211C46))
                .activitySystemActionForegroundColor(Color(light: 0xC93665, dark: 0xFF9ABC))
        } dynamicIsland: { context in
            let p = Palette.dark   // 아일랜드 배경은 항상 검정
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandMascot(state: context.state).frame(width: 60, height: 60)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RingView(mode: context.state.mode, palette: p).frame(width: 48, height: 48)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("해주 타이머").font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(p.ink2)
                        TimeText(state: context.state)
                            .font(.system(size: 36, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ActionRow(state: context.state, palette: p, withReset: true)
                }
            } compactLeading: {
                IslandMascot(state: context.state, faceOnly: true).frame(width: 22, height: 22)
            } compactTrailing: {
                TimeText(state: context.state, short: true)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(p.accent)
                    .frame(maxWidth: 52)
            } minimal: {
                RingView(mode: context.state.mode, palette: p)
            }
            .keylineTint(p.accent)
        }
    }
}

// MARK: 상태 판별

private enum Phase { case running, paused, done }

private func phase(_ s: AlarmPresentationState) -> Phase {
    switch s.mode {
    case .countdown: return .running
    case .paused: return .paused
    default: return .done
    }
}

private func mood(_ s: AlarmPresentationState) -> MascotMood {
    switch phase(s) {
    case .running: return .smile
    case .paused: return .sleep
    case .done: return .cheer
    }
}

private struct IslandMascot: View {
    let state: AlarmPresentationState
    var faceOnly = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        MascotView(night: scheme == .dark, mood: mood(state), faceOnly: faceOnly)
    }
}

// MARK: 잠금화면 카드 (360×160 기준)

private struct LockScreenView: View {
    let state: AlarmPresentationState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = Palette.of(scheme)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                MascotView(night: p.isNight, mood: mood(state)).frame(width: 66, height: 66)
                VStack(alignment: .leading, spacing: 0) {
                    Text("해주 타이머").font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(p.ink2)
                    if phase(state) == .done {
                        Text("다 했어요!").font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundStyle(p.ink).lineLimit(1).minimumScaleFactor(0.6)
                    } else {
                        TimeText(state: state)
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .foregroundStyle(p.ink)
                    }
                }
                Spacer(minLength: 0)
                RingView(mode: state.mode, palette: p).frame(width: 49, height: 49)
            }
            Text(statusText).font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(p.ink2)
            ActionRow(state: state, palette: p, withReset: false)
        }
        .padding(16)
    }

    private var statusText: String {
        switch phase(state) {
        case .running: return "조금씩, 차근차근"
        case .paused: return "잠깐 쉬고 있어요"
        case .done: return "해주야, 다 했어요!"
        }
    }
}

// MARK: 공통 조각

/// 남은 시간 (카운트다운 중엔 시스템이 자동 갱신)
private struct TimeText: View {
    let state: AlarmPresentationState
    var short = false

    var body: some View {
        Group {
            switch state.mode {
            case .countdown(let cd):
                Text(timerInterval: Date.now...max(Date.now, cd.fireDate), countsDown: true)
            case .paused(let ps):
                Text(short ? shortTime(ps.totalCountdownDuration - ps.previouslyElapsedDuration)
                           : mmss(ps.totalCountdownDuration - ps.previouslyElapsedDuration))
            default:
                Text(short ? "끝!" : "00:00")
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func shortTime(_ s: TimeInterval) -> String {
        let v = max(0, Int(s.rounded(.up)))
        return "\(v / 60):" + String(format: "%02d", v % 60)
    }
}

/// 원형 진행 링: 남은 비율 (끝나면 빈 링)
private struct RingView: View {
    let mode: AlarmPresentationState.Mode
    let palette: Palette

    var body: some View {
        Group {
            switch mode {
            case .countdown(let cd):
                let start = cd.fireDate.addingTimeInterval(-cd.totalCountdownDuration)
                ProgressView(timerInterval: min(start, cd.fireDate)...cd.fireDate, countsDown: true,
                             label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .progressViewStyle(.circular)
            case .paused(let ps):
                ProgressView(value: max(0, ps.totalCountdownDuration - ps.previouslyElapsedDuration),
                             total: max(1, ps.totalCountdownDuration),
                             label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .progressViewStyle(.circular)
            default:
                Circle().stroke(palette.line, lineWidth: 5).padding(2.5)
            }
        }
        .tint(palette.accent)
        .accessibilityHidden(true)
    }
}

/// 큰 버튼 (잠금화면 1개 / 아일랜드 확장은 주 버튼 + 처음)
private struct ActionRow: View {
    let state: AlarmPresentationState
    let palette: Palette
    let withReset: Bool

    var body: some View {
        let id = state.alarmID.uuidString
        HStack(spacing: 8) {
            switch phase(state) {
            case .running:
                big(PauseTimerIntent(alarmID: id), "잠깐 쉬어요", "pause.fill", palette.pause)
                if withReset { reset(id) }
            case .paused:
                big(ResumeTimerIntent(alarmID: id), "계속해요", "play.fill", palette.accent)
                if withReset { reset(id) }
            case .done:
                big(StopAlarmIntent(alarmID: id), "확인했어요", "checkmark", palette.accent)
            }
        }
    }

    private func big<I: AppIntent>(_ intent: I, _ text: String, _ icon: String, _ bg: Color) -> some View {
        Button(intent: intent) {
            Label(text, systemImage: icon)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(palette.onAccent)
                .background(bg, in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private func reset(_ id: String) -> some View {
        Button(intent: CancelTimerIntent(alarmID: id)) {
            Text("처음")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .frame(width: 124).frame(minHeight: 44)
                .foregroundStyle(.white)
                .background(Palette.dark.surface, in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}
