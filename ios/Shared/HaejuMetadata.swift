import AlarmKit

/// AlarmKit 알람에 붙는 메타데이터. 앱과 위젯(잠금화면 표시)이 같이 씀.
struct HaejuMetadata: AlarmMetadata {
    enum Kind: String, Codable, Hashable, Sendable {
        case timer   // 타이머
        case clock   // 정한 시각 알람
    }
    var kind: Kind
    var totalSeconds: Int
}
