import SwiftUI
import WidgetKit
import AppIntents

/// 홈 화면 위젯: 누르면 앱을 열지 않고 바로 타이머 시작
struct PresetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HaejuPresetWidget", provider: PresetProvider()) { _ in
            PresetWidgetView()
        }
        .configurationDisplayName("해주 타이머 바로 시작")
        .description("누르면 바로 타이머가 시작돼요.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PresetEntry: TimelineEntry { let date: Date }

struct PresetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PresetEntry { PresetEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (PresetEntry) -> Void) {
        completion(PresetEntry(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PresetEntry>) -> Void) {
        completion(Timeline(entries: [PresetEntry(date: .now)], policy: .never))
    }
}

struct PresetWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    private var p: Palette { .of(scheme) }
    private var small: Bool { family == .systemSmall }
    private var minutes: [Int] { small ? [1, 3, 5, 10] : [1, 3, 5, 10, 15, 30] }

    var body: some View {
        Group {
            if small {
                VStack(alignment: .leading, spacing: 8) {
                    hint
                    grid(columns: 2, colSpacing: 5)
                }
            } else {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        MascotView(night: p.isNight).frame(width: 72, height: 72)
                        Spacer(minLength: 0)
                        Text("해주의 타이머").font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(p.ink)
                        hint
                    }
                    .frame(width: 116, alignment: .leading)
                    grid(columns: 3, colSpacing: 6)
                }
            }
        }
        .containerBackground(p.surface, for: .widget)
    }

    private var hint: some View {
        Text("누르면 시작해요").font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(p.ink2)
    }

    private func grid(columns: Int, colSpacing: CGFloat) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: colSpacing), count: columns), spacing: 8) {
            ForEach(minutes, id: \.self) { m in
                Button(intent: StartTimerIntent(minutes: m)) {
                    Label("\(m)분", systemImage: "play.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 49)
                        .foregroundStyle(p.ink)
                        .background(p.chip, in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(m)분 타이머 시작")
            }
        }
    }
}
