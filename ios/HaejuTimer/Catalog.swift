import SwiftUI

/// 일반 벨소리 (타이머·매일 알람 공용, 사용자가 고름)
enum BellSound: String, CaseIterable, Codable, Identifiable {
    case sparkle, doremi, xylo
    var id: String { rawValue }
    var file: String {
        switch self {
        case .sparkle: "bell_sparkle.wav"
        case .doremi:  "bell_doremi.wav"
        case .xylo:    "bell_xylo.wav"
        }
    }
    var title: String {
        switch self {
        case .sparkle: "반짝 오르골"
        case .doremi:  "도레미 종"
        case .xylo:    "포근 실로폰"
        }
    }
}

/// 캐릭터 (색이 다른 여러 종, 사용자가 고름)
enum MascotChar: String, CaseIterable, Codable, Identifiable {
    case pink, grape, sky, mint
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pink:  "분홍"
        case .grape: "포도"
        case .sky:   "하늘"
        case .mint:  "민트"
        }
    }
    var skin: MascotSkin {
        switch self {
        case .pink:  .pink
        case .grape: .grape
        case .sky:   .sky
        case .mint:  .mint
        }
    }
}

/// 상황별 타이머 — 시간·종료 멘트·전용 종료음이 미리 정해져 있다.
struct Situation: Identifiable {
    let id: String
    let name: String
    let emoji: String
    let seconds: Int
    let runningTitle: String
    let endMessage: String
    let soundFile: String

    /// 기본 시간: 양치 3분 · 식사 20분 · 손 씻기 30초 · 정리정돈 5분
    static let all: [Situation] = [
        Situation(id: "brush", name: "양치",     emoji: "🪥", seconds: 180,
                  runningTitle: "양치 중이에요",   endMessage: "양치 끝~ 반짝반짝!", soundFile: "end_brush.wav"),
        Situation(id: "meal",  name: "식사",     emoji: "🍚", seconds: 1200,
                  runningTitle: "맛있게 먹는 중",  endMessage: "식사 잘 했어요!",    soundFile: "end_meal.wav"),
        Situation(id: "wash",  name: "손 씻기",  emoji: "🧼", seconds: 30,
                  runningTitle: "뽀득뽀득",        endMessage: "깨끗해졌어요!",      soundFile: "end_wash.wav"),
        Situation(id: "tidy",  name: "정리정돈", emoji: "🧸", seconds: 300,
                  runningTitle: "정리하는 중",     endMessage: "정리 끝! 최고예요!", soundFile: "end_tidy.wav"),
    ]

    var label: String { timeLabel(seconds) }
}

/// "3분" / "30초" / "1분 30초"
func timeLabel(_ seconds: Int) -> String {
    let m = seconds / 60, s = seconds % 60
    if s == 0 { return "\(m)분" }
    return m == 0 ? "\(s)초" : "\(m)분 \(s)초"
}
