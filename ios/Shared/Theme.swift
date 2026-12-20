import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// 라이트/다크에 따라 자동으로 바뀌는 색 (Live Activity 배경처럼 환경값을 못 받는 곳용)
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { trait in
            UIColor(Color(hex: trait.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

/// 디자인 명세(04-design-spec.md §4) 토큰
struct Palette {
    let bg: Color          // 화면 배경
    let surface: Color     // 카드
    let ink: Color         // 주 글자
    let ink2: Color        // 보조 글자
    let line: Color        // 구분선 / 빈 진행 링
    let dial: Color
    let dialEdge: Color
    let accent: Color      // 시작·완료·진행 호
    let pause: Color       // 일시정지 버튼
    let chip: Color        // 선택 칩·보조 버튼
    let wedge: Color       // 부채꼴 원색
    let wedgeAlpha: Double
    let onAccent: Color    // 주 버튼 글자
    let amber: Color       // 폭죽
    let isNight: Bool

    static let light = Palette(
        bg: Color(hex: 0xFFF7FA), surface: .white, ink: Color(hex: 0x3D2233), ink2: Color(hex: 0x795C70),
        line: Color(hex: 0xE6CEDA), dial: Color(hex: 0xFFFDFE), dialEdge: Color(hex: 0xFFD9E6),
        accent: Color(hex: 0xC93665), pause: Color(hex: 0x6750C6), chip: Color(hex: 0xFBE4ED),
        wedge: Color(hex: 0x795C70), wedgeAlpha: 0.72, onAccent: .white, amber: Color(hex: 0xB98626),
        isNight: false)

    static let dark = Palette(
        bg: Color(hex: 0x14112C), surface: Color(hex: 0x211C46), ink: Color(hex: 0xF3EFFF), ink2: Color(hex: 0xC3B8D6),
        line: Color(hex: 0x4A3D8C), dial: Color(hex: 0x282152), dialEdge: Color(hex: 0x4A3D8C),
        accent: Color(hex: 0xFF9ABC), pause: Color(hex: 0xC3B4FF), chip: Color(hex: 0x392A55),
        wedge: Color(hex: 0xFF9ABC), wedgeAlpha: 0.52, onAccent: Color(hex: 0x14112C), amber: Color(hex: 0xB98626),
        isNight: true)

    static func of(_ scheme: ColorScheme) -> Palette { scheme == .dark ? .dark : .light }
}

/// 폰의 다크/라이트 설정과 무관하게 '시간대'로만 주간/야간을 정한다.
/// 야간: 저녁 7시 ~ 아침 7시 (그 사이에만 화면을 살짝 덮어 눈부심을 줄이고 캐릭터가 잠든다)
enum TimeTheme {
    static func isNight(at date: Date = .now) -> Bool {
        let h = Calendar.current.component(.hour, from: date)
        return h >= 19 || h < 7
    }
}

/// "05:00" 형식
func mmss(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return String(format: "%02d:%02d", s / 60, s % 60)
}

/// VoiceOver 용 "4분 32초"
func spokenTime(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    let m = s / 60, r = s % 60
    if m == 0 { return "\(r)초" }
    return r == 0 ? "\(m)분" : "\(m)분 \(r)초"
}
