# 해주의 타이머 — iOS 네이티브 앱 진행 기록

> 컨텍스트 압축·작업 중단에도 연속성을 잃지 않기 위한 핸드오프 문서.
> 마지막 갱신: 2026-12-20

## 개요
기존 웹앱(`../index.html`, PWA)을 Xcode용 네이티브 iOS 앱(SwiftUI)으로 옮기고 기능을 확장한 프로젝트.
- 위치: `ios/`
- 프로젝트 생성: **XcodeGen** (`project.yml` → `xcodegen generate`)
- 번들 ID: `kr.haeju.timer` (위젯 `.widget`, 테스트 `.tests`)
- 배포 타깃: iOS 26.0 / 빌드 도구: Xcode 27.x (iOS 27 SDK)
- **현재 버전: 1.2 (빌드 3)**

## 빌드 / 실행 / 테스트 (검증된 명령)
```bash
cd ios
xcodegen generate
# 빌드
xcodebuild -project HaejuTimer.xcodeproj -scheme HaejuTimer -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build
# 유닛 테스트
xcrun simctl uninstall booted kr.haeju.timer
xcodebuild test -project HaejuTimer.xcodeproj -scheme HaejuTimer \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO -only-testing:HaejuTimerTests
# 설치/실행/스크린샷
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/HaejuTimer.app
xcrun simctl launch booted kr.haeju.timer
xcrun simctl io booted screenshot /tmp/shot.png
```
- `build/` 는 .gitignore 처리됨(커밋 금지).
- **UI 테스트(XCUITest)는 쓰지 않음**: 다이얼이 `TimelineView(.animation)`로 계속 애니메이션 → XCUITest "앱 유휴 대기"가 끝나지 않아 멈춤. 대신 **유닛 테스트 + 시뮬레이터 스크린샷**으로 검증.

## 구조
- `HaejuTimer/` 앱 본체
  - `ContentView.swift` 화면 전체(카드들) + `AlarmRow`/`SituationRow` 서브뷰
  - `TimerStore.swift` 상태·AlarmKit 연동(`@Observable`, 단일 인스턴스 `.shared`). 저장은 UserDefaults
  - `DialView.swift` 시계 다이얼 Canvas
  - `Catalog.swift` 벨소리/캐릭터/상황 정의 + `timeLabel`
  - `AudioPreview.swift` 벨 미리듣기(AVAudioPlayer)
  - `Resources/*.wav` 알람·종료음(아래 "음원")
- `Shared/` 앱+위젯 공용: `Theme.swift`(팔레트·`TimeTheme`), `Mascot.swift`(그리기·`MascotSkin`), `HaejuMetadata.swift`, `TimerIntents.swift`
- `HaejuWidget/` 잠금화면 Live Activity + 위젯 (이번 세션 기능 변경에선 거의 손대지 않음)
- `HaejuTimerTests/` 유닛 테스트 (`AlarmLogicTests`, `CatalogTests`) — 현재 **9개 전부 통과**
- `design/` 캐릭터 소스 + 음원 생성 스크립트(`make_bell.py`, `make_sounds.py`)

## 구현된 기능 (세션 누적)
1. **웹앱 → 네이티브 포팅**: 화면·기능 이식. AlarmKit(iOS26) 기반이라 무음/백그라운드/잠금화면에서도 울림.
2. **테마 = 시간대 기반**: 폰 다크/라이트 무시(`.preferredColorScheme(.light)`). 야간(저녁 7시~아침 7시, `TimeTheme.isNight`)엔 색은 밝게 두고 화면 전체에 은은한 딤 오버레이 + 캐릭터만 잠자는 표정.
3. **매일 알람 여러 개(최대 5)**: 각 이름·시각·캐릭터(표정). 추가/삭제/수정. `DailyAlarm` 모델, JSON 저장. v1.0 단일 알람 1회 자동 이전.
4. **벨소리 선택(일반)**: `BellSound` 3종 — 반짝 오르골(기본)/도레미 종/포근 실로폰. 타이머+매일 알람 공용. 고르면 `AudioPreview`로 미리듣기. 켜진 알람은 자동 재등록.
5. **상황별 타이머**: `Situation.all` — 양치/식사/손 씻기/정리정돈. 누르면 그 시간 카운트다운, 끝나면 **전용 종료 멘트+종료음**. 타이머 도는 중엔 비활성.
6. **상황별 시간 설정 장치**: 각 행의 슬라이더 버튼 → 분·초 휠 펼침 → 즉시 저장(`situationSeconds`). 5초~59:59.
7. **캐릭터 선택**: `MascotChar` 4색(분홍/포도/하늘/민트). `MascotPainter`를 `MascotSkin`(색) 기반으로 리팩터(위젯은 `night:` 호환 유지). 다이얼·알람행 아이콘에 반영.

## 정한 기본값 (지정 안 된 세부)
- 상황 기본 시간: 양치 **3분**, 식사 **20분**, 손 씻기 **30초**, 정리정돈 **5분**
- 상황 종료 멘트/음: 양치"양치 끝~ 반짝반짝!"(end_brush) · 식사"식사 잘 했어요!"(end_meal) · 손씻기"깨끗해졌어요!"(end_wash) · 정리"정리 끝! 최고예요!"(end_tidy)
- 야간 구간: 19:00~07:00, 딤 농도 0x1A1340 16%
- 캐릭터 상징: 모두 하트(밤 테마의 달 심볼은 위젯 호환용으로만 남김)

## 음원 (`HaejuTimer/Resources/`, 모두 모노 44.1kHz WAV, 3초 미만)
- 일반 벨: `bell_sparkle.wav`(반짝 오르골, 4.2s) / `bell_doremi.wav` / `bell_xylo.wav`
- 상황 종료음: `end_brush.wav` / `end_meal.wav` / `end_wash.wav` / `end_tidy.wav`
- 재생성: `python3 design/make_sounds.py` (반짝 오르골은 `make_bell.py`). numpy 필요.

## QA 스크린샷 팁
탭/스크롤 자동화 도구(idb 등)가 없어, 화면 아래 카드 확인 땐 **임시 DEBUG 훅**(`-ScrollTo`/`-OpenEditor` launch 인자 + ScrollViewReader)을 잠깐 넣어 `simctl launch ... <arg>` 로 찍고 **반드시 제거**해 왔음. 현재 코드엔 QA 훅 없음(커밋 전 `grep -rn "ScrollTo\|SeedAlarms\|OpenEditor"` 로 확인).

## 하지 않은 것 / 주의
- 앱스토어 제출·서명·계정 작업 안 함. 실기기 설치 시 Xcode Signing에서 팀만 선택.
- 실제 소리 울림(무음 스위치/백그라운드)은 **실기기**에서 최종 확인 필요. 시뮬레이터는 빌드·번들·로직·UI까지만.
- 위젯/Live Activity의 야간 색·캐릭터 선택 연동은 범위 밖(앱 화면 위주).

## 다음 후보 (미착수)
- 상황 타이머의 잠금화면/위젯에 상황별 캐릭터·색 반영
- 상황 추가/편집(사용자 정의 상황) UI
- 벨소리를 매일 알람별로 따로 지정
