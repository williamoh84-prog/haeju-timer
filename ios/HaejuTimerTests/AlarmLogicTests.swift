import XCTest
@testable import HaejuTimer

/// 매일 알람 추가·삭제·상한(5개)·수정 로직 검증.
/// (켜지 않은 알람은 AlarmKit 를 건드리지 않으므로 시뮬레이터에서 순수 로직만 돈다)
@MainActor
final class AlarmLogicTests: XCTestCase {
    private func reset(_ store: TimerStore) {
        for a in store.alarms { store.deleteAlarm(a.id) }
    }

    func testAddCapsAtFive() {
        let store = TimerStore.shared
        reset(store)
        XCTAssertTrue(store.alarms.isEmpty)

        for _ in 0..<7 { store.addAlarm() }        // 7번 눌러도
        XCTAssertEqual(store.alarms.count, TimerStore.maxAlarms, "최대 5개까지만 추가된다")

        // 예시 이름이 순서대로 채워진다
        XCTAssertEqual(store.alarms[0].name, "아침 준비")
        XCTAssertEqual(store.alarms[1].name, "밥 먹기")
        XCTAssertEqual(store.alarms[2].name, "잠자기")
    }

    func testDeleteThenAddAgain() {
        let store = TimerStore.shared
        reset(store)
        for _ in 0..<5 { store.addAlarm() }
        XCTAssertEqual(store.alarms.count, 5)

        let victim = store.alarms[1].id
        store.deleteAlarm(victim)
        XCTAssertEqual(store.alarms.count, 4, "하나 삭제하면 4개")
        XCTAssertFalse(store.alarms.contains { $0.id == victim }, "삭제한 알람은 사라진다")

        store.addAlarm()                            // 상한 아래로 내려오면 다시 추가 가능
        XCTAssertEqual(store.alarms.count, 5)
    }

    func testUpdateFields() async {
        let store = TimerStore.shared
        reset(store)
        store.addAlarm()
        let id = store.alarms[0].id

        await store.updateAlarm(id, name: "목욕", hour: 19, minute: 30, mood: .sleep)
        let a = store.alarms[0]
        XCTAssertEqual(a.name, "목욕")
        XCTAssertEqual(a.hour, 19)
        XCTAssertEqual(a.minute, 30)
        XCTAssertEqual(a.mood, .sleep)
    }
}
