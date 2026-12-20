import XCTest
@testable import HaejuTimer

/// 벨소리·캐릭터·상황별 타이머 카탈로그와 선택 로직 검증.
@MainActor
final class CatalogTests: XCTestCase {

    func testSituationDefaults() {
        XCTAssertEqual(Situation.all.count, 4)
        let brush = Situation.all.first { $0.id == "brush" }!
        XCTAssertEqual(brush.seconds, 180)
        XCTAssertEqual(brush.label, "3분")
        XCTAssertEqual(brush.endMessage, "양치 끝~ 반짝반짝!")
        XCTAssertEqual(Situation.all.first { $0.id == "meal" }!.seconds, 1200)
        XCTAssertEqual(Situation.all.first { $0.id == "wash" }!.label, "30초")
        XCTAssertEqual(Situation.all.first { $0.id == "tidy" }!.seconds, 300)
    }

    func testBellAndCharacterCatalog() {
        XCTAssertEqual(BellSound.allCases.count, 3)
        XCTAssertEqual(BellSound.sparkle.file, "bell_sparkle.wav")
        XCTAssertEqual(MascotChar.allCases.count, 4)
    }

    /// 모든 벨·상황 종료음 파일이 앱 번들에 들어 있는지
    func testAllSoundFilesBundled() {
        let files = BellSound.allCases.map(\.file) + Situation.all.map(\.soundFile)
        for f in files {
            let name = (f as NSString).deletingPathExtension
            let ext = (f as NSString).pathExtension
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: ext), "\(f) 번들 누락")
        }
    }

    func testSituationTimeSetting() {
        let store = TimerStore.shared
        let meal = Situation.all.first { $0.id == "meal" }!
        XCTAssertEqual(store.seconds(for: meal), 1200)      // 기본 20분

        store.setSituationSeconds("meal", 15 * 60)
        XCTAssertEqual(store.seconds(for: meal), 900)       // 15분으로 변경

        store.setSituationSeconds("meal", 1)               // 하한 5초로 보정
        XCTAssertEqual(store.seconds(for: meal), 5)
        store.setSituationSeconds("meal", 1200)            // 원복
    }

    func testTimeLabel() {
        XCTAssertEqual(timeLabel(180), "3분")
        XCTAssertEqual(timeLabel(30), "30초")
        XCTAssertEqual(timeLabel(90), "1분 30초")
    }

    func testSelectionPersistsInMemory() async {
        let store = TimerStore.shared
        for a in store.alarms { store.deleteAlarm(a.id) }   // 알람 비우면 setBell 은 AlarmKit 안 건드림

        await store.setBell(.doremi)
        XCTAssertEqual(store.bell, .doremi)
        store.setCharacter(.mint)
        XCTAssertEqual(store.character, .mint)

        await store.setBell(.sparkle)                       // 원복
        store.setCharacter(.pink)
    }
}
