import SwiftUI

/// 시계 다이얼 (디자인 명세 §5 다이얼, R=157pt 기준 비율).
/// 그리는 순서: 다이얼 → 부채꼴 → 진행 호 → 눈금·숫자 → 바늘 → 캐릭터 → 폭죽
struct DialView: View {
    let store: TimerStore
    let palette: Palette
    var isNight: Bool = false            // 시간대(밤) 여부: 색이 아니라 캐릭터 표정만 바꾼다
    var skin: MascotSkin = .pink         // 선택한 캐릭터 색
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 캔버스 한 변 대비 다이얼 반지름. 폭죽이 다이얼 바깥으로 나가므로 여백을 둠 (314pt 다이얼 / 358pt 캔버스)
    static let dialRatio: CGFloat = 157 / 358

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
            Canvas { ctx, size in
                draw(ctx, size: min(size.width, size.height), now: tl.date)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func draw(_ ctx: GraphicsContext, size: CGFloat, now: Date) {
        let c = size / 2
        let R = size * Self.dialRatio
        let u = R / 157                      // 명세 pt → 현재 크기 배율
        let center = CGPoint(x: c, y: c)
        func circle(_ r: CGFloat, _ x: CGFloat = c, _ y: CGFloat = c) -> Path {
            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        func pt(_ a: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: c + sin(a) * r, y: c - cos(a) * r) }

        // 다이얼 + 외곽선
        ctx.fill(circle(R), with: .color(palette.dial))
        ctx.stroke(circle(R - 2 * u), with: .color(palette.dialEdge), lineWidth: 4 * u)

        // 부채꼴 + 진행 호 + 끝점 (진행·멈춤일 때만)
        let progress = store.phase == .idle ? 0 : store.fraction(at: now)
        if progress > 0 {
            let rr = R * 0.9427
            if progress >= 1 {
                ctx.fill(circle(rr), with: .color(palette.wedge.opacity(palette.wedgeAlpha)))
                ctx.stroke(circle(rr), with: .color(palette.accent), lineWidth: R * 0.0573)
            } else {
                let start = Angle.degrees(-90), end = Angle.degrees(-90 + 360 * progress)
                var wedge = Path()
                wedge.move(to: center)
                wedge.addArc(center: center, radius: rr, startAngle: start, endAngle: end, clockwise: false)
                wedge.closeSubpath()
                ctx.fill(wedge, with: .color(palette.wedge.opacity(palette.wedgeAlpha)))
                var arc = Path()
                arc.addArc(center: center, radius: rr, startAngle: start, endAngle: end, clockwise: false)
                ctx.stroke(arc, with: .color(palette.accent),
                           style: StrokeStyle(lineWidth: R * 0.0573, lineCap: .round))
                let tip = pt(CGFloat(progress) * 2 * .pi, rr)
                ctx.fill(circle(R * 0.0382, tip.x, tip.y), with: .color(palette.accent))
            }
        }

        // 눈금 60개 (5번째마다 큰 눈금)
        for i in 0..<60 {
            let a = CGFloat(i) * .pi / 30, big = i % 5 == 0
            var p = Path()
            p.move(to: pt(a, R * 0.90))
            p.addLine(to: pt(a, R * (big ? 0.83 : 0.87)))
            ctx.stroke(p, with: .color(big ? palette.ink : palette.ink2),
                       style: StrokeStyle(lineWidth: R * (big ? 0.0159 : 0.0064), lineCap: .round))
        }
        // 숫자 1~12
        for n in 1...12 {
            ctx.draw(Text("\(n)").font(.system(size: 18 * u, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.ink),
                     at: pt(CGFloat(n) * .pi / 6, R * 0.73))
        }

        // 바늘: 항상 현재 시각 (남은 시간을 가리키지 않음)
        let comps = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: now)
        let sec = Double(comps.second ?? 0) + Double(comps.nanosecond ?? 0) / 1e9
        let minute = Double(comps.minute ?? 0) + sec / 60
        let hour = Double((comps.hour ?? 0) % 12) + minute / 60
        func hand(_ deg: Double, _ len: CGFloat, _ w: CGFloat, _ col: Color) {
            var p = Path()
            p.move(to: center)
            p.addLine(to: pt(CGFloat(deg * .pi / 180), len))
            ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
        }
        hand(30 * hour, R * 0.43, R * 0.0382, palette.ink)
        hand(6 * minute, R * 0.63, R * 0.0255, palette.ink2)
        if !reduceMotion { hand(6 * sec, R * 0.68, R * 0.0096, palette.accent) }

        // 캐릭터: 몸통 중심(100,110)을 다이얼 중심에 맞춤
        let ringing = store.ringing != nil
        let mood: MascotMood = ringing ? .cheer
            : (isNight && store.phase != .running ? .sleep : .smile)
        let frame = R * 0.5096
        let scale = frame / 200
        let elapsed = store.burstStart.map { now.timeIntervalSince($0) * 1000 } ?? .infinity
        let jump = (ringing && !reduceMotion) ? Self.jumpOffset(ms: elapsed) * (frame / 80) : 0
        var mc = ctx
        mc.translateBy(x: c - 100 * scale, y: c - 110 * scale - jump)
        mc.scaleBy(x: scale, y: scale)
        // 선택한 캐릭터 색으로, 밤엔 표정만 잠들게
        MascotPainter.draw(mc, skin: skin, mood: mood)

        // 폭죽 12개 (로즈·보라·앰버 각 4개), 1.4초 한 번
        if ringing && !reduceMotion && elapsed < 1400 {
            let cols = [palette.accent, palette.pause, palette.amber]
            let t = elapsed / 1400
            let alpha: Double = elapsed < 200 ? elapsed / 200 : (elapsed < 900 ? 1 : max(0, 1 - (elapsed - 900) / 500))
            let out = 18 * u * CGFloat(1 - pow(1 - t, 2))     // 바깥쪽 18pt (easeOut)
            let down = 24 * u * CGFloat(t * t)                 // 아래쪽 24pt
            for i in 0..<12 {
                let a = CGFloat(i) * .pi / 6 + .pi / 12
                let base = pt(a, R * 1.07 + out)
                var pc = ctx
                pc.opacity = alpha
                pc.translateBy(x: base.x, y: base.y + down)
                pc.rotate(by: .radians(Double(a) + (i % 2 == 0 ? 20 : -20) * t * .pi / 180))
                let w = 4 * u, h = 8 * u
                pc.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: w / 2),
                        with: .color(cols[i % 3]))
            }
        }
    }

    /// 환호 점프: 1주기 900ms (0~400 상승 easeOut, 400~800 하강 easeIn, 800~900 휴식), 2회 후 정지. 단위 pt(80pt 프레임 기준)
    static func jumpOffset(ms: Double) -> CGFloat {
        guard ms >= 0, ms < 1800 else { return 0 }
        let t = ms.truncatingRemainder(dividingBy: 900)
        if t < 400 { let x = t / 400; return CGFloat(8 * (1 - pow(1 - x, 2))) }
        if t < 800 { let x = (t - 400) / 400; return CGFloat(8 * (1 - x * x)) }
        return 0
    }
}
