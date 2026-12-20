import SwiftUI

enum MascotMood: String, Codable { case smile, sleep, cheer }

/// 캐릭터 색(몸통·얼굴·상징). 여러 캐릭터를 색만 바꿔 표현한다.
struct MascotSkin: Equatable {
    var body: Color
    var face: Color
    var symbol: Color
    var moon: Bool          // true면 달, false면 하트

    static let pink  = MascotSkin(body: Color(hex: 0xF6B3C8), face: Color(hex: 0x663248), symbol: Color(hex: 0xC93665), moon: false)
    static let grape = MascotSkin(body: Color(hex: 0xB7A6EF), face: Color(hex: 0x302544), symbol: Color(hex: 0x7A5AF0), moon: false)
    static let sky   = MascotSkin(body: Color(hex: 0x9EC6F0), face: Color(hex: 0x25406A), symbol: Color(hex: 0x3B7DD8), moon: false)
    static let mint  = MascotSkin(body: Color(hex: 0x9FE3C8), face: Color(hex: 0x245244), symbol: Color(hex: 0x1FA67A), moon: false)

    /// 위젯 등 night 불리언만 아는 곳에서 쓰는 과거 호환 (밤=보라+달)
    static func compat(night: Bool) -> MascotSkin {
        night ? MascotSkin(body: Color(hex: 0xB7A6EF), face: Color(hex: 0x302544), symbol: Color(hex: 0xFFE5A3), moon: true) : .pink
    }
}

/// 오리지널 캐릭터 '하루방울' — 디자인 SVG(viewBox 0 0 200 200, 몸통 중심 100,110)를 그대로 옮김.
/// 그리는 순서: 몸통 → 발 → 팔 → 상징(하트/달) → 눈 → 입. fill 만 사용.
enum MascotPainter {
    /// ctx 의 (0,0)~(200,200) 좌표계에 그림. 호출하는 쪽에서 translate/scale 할 것.
    static func draw(_ ctx: GraphicsContext, night: Bool, mood: MascotMood) {
        draw(ctx, skin: .compat(night: night), mood: mood)
    }

    static func draw(_ ctx: GraphicsContext, skin: MascotSkin, mood: MascotMood) {
        let body = skin.body
        let face = skin.face

        ctx.fill(ellipse(100, 110, 66, 60), with: .color(body))
        ctx.fill(ellipse(72, 163, 20, 10), with: .color(body))
        ctx.fill(ellipse(128, 163, 20, 10), with: .color(body))

        if mood == .cheer {
            ctx.fill(cheerArm(left: true), with: .color(body))
            ctx.fill(cheerArm(left: false), with: .color(body))
        } else {
            ctx.fill(ellipse(39, 123, 13, 21), with: .color(body))
            ctx.fill(ellipse(161, 123, 13, 21), with: .color(body))
        }

        if skin.moon {
            ctx.fill(moon, with: .color(skin.symbol))
        } else {
            ctx.fill(heart, with: .color(skin.symbol))
        }

        switch mood {
        case .smile:
            ctx.fill(ellipse(79, 111, 5, 7), with: .color(face))
            ctx.fill(ellipse(121, 111, 5, 7), with: .color(face))
            var m = Path()
            m.move(to: p(88, 131)); m.addQuadCurve(to: p(112, 131), control: p(100, 143))
            m.addLine(to: p(112, 137)); m.addQuadCurve(to: p(88, 137), control: p(100, 150))
            m.closeSubpath()
            ctx.fill(m, with: .color(face))
        case .sleep:
            for dx: CGFloat in [0, 42] {
                var e = Path()
                e.move(to: p(68 + dx, 106)); e.addQuadCurve(to: p(90 + dx, 106), control: p(79 + dx, 117))
                e.addLine(to: p(90 + dx, 112)); e.addQuadCurve(to: p(68 + dx, 112), control: p(79 + dx, 124))
                e.closeSubpath()
                ctx.fill(e, with: .color(face))
            }
            ctx.fill(ellipse(100, 136, 5, 7), with: .color(face))
        case .cheer:
            for dx: CGFloat in [0, 42] {
                var e = Path()
                e.move(to: p(67 + dx, 113)); e.addQuadCurve(to: p(91 + dx, 113), control: p(79 + dx, 90))
                e.addLine(to: p(86 + dx, 117)); e.addQuadCurve(to: p(72 + dx, 117), control: p(79 + dx, 105))
                e.closeSubpath()
                ctx.fill(e, with: .color(face))
            }
            var m = Path()
            m.move(to: p(85, 129)); m.addQuadCurve(to: p(115, 129), control: p(100, 125))
            m.addCurve(to: p(85, 129), control1: p(115, 154), control2: p(85, 154))
            m.closeSubpath()
            ctx.fill(m, with: .color(face))
        }
    }

    // MARK: 도형

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    private static func cheerArm(left: Bool) -> Path {
        // 왼팔 좌표를 x=100 기준으로 좌우 반전하면 오른팔
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { left ? p(x, y) : p(200 - x, y) }
        var a = Path()
        a.move(to: q(46, 108))
        a.addCurve(to: q(28, 67), control1: q(17, 95), control2: q(17, 69))
        a.addCurve(to: q(56, 88), control1: q(39, 65), control2: q(42, 82))
        a.closeSubpath()
        return a
    }

    private static var heart: Path {
        var h = Path()
        h.move(to: p(100, 61))
        h.addCurve(to: p(77, 27), control1: p(89, 51), control2: p(70, 39))
        h.addCurve(to: p(100, 31), control1: p(84, 15), control2: p(97, 23))
        h.addCurve(to: p(123, 27), control1: p(103, 23), control2: p(116, 15))
        h.addCurve(to: p(100, 61), control1: p(130, 39), control2: p(111, 51))
        h.closeSubpath()
        return h
    }

    private static var moon: Path {
        var m = Path()
        m.move(to: p(116, 17))
        m.addCurve(to: p(96, 62), control1: p(82, 10), control2: p(69, 50))
        m.addCurve(to: p(132, 42), control1: p(114, 70), control2: p(133, 56))
        m.addCurve(to: p(103, 29), control1: p(119, 56), control2: p(97, 43))
        m.addCurve(to: p(116, 17), control1: p(106, 23), control2: p(111, 20))
        m.closeSubpath()
        return m
    }
}

/// 위젯·잠금화면용 캐릭터.
/// faceOnly: 22pt 같은 아주 작은 자리에서 표정이 보이도록 얼굴+상징만 크게 잘라 보여 줌.
struct MascotView: View {
    var night: Bool = false
    var skin: MascotSkin? = nil
    var mood: MascotMood = .smile
    var faceOnly = false

    var body: some View {
        Canvas { ctx, size in
            // 보여 줄 SVG 영역 (전체 / 얼굴 크롭)
            let crop = faceOnly ? CGRect(x: 30, y: 14, width: 140, height: 140)
                                : CGRect(x: 0, y: 0, width: 200, height: 200)
            let s = min(size.width, size.height) / crop.width
            var c = ctx
            c.translateBy(x: (size.width - crop.width * s) / 2 - crop.minX * s,
                          y: (size.height - crop.height * s) / 2 - crop.minY * s)
            c.scaleBy(x: s, y: s)
            MascotPainter.draw(c, skin: skin ?? .compat(night: night), mood: mood)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
