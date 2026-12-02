# neulbo MEDIA INFO — 작업 일지

- 저장소: https://github.com/neulbo00/neulbo-media-info
- 브랜치: `main` | 기준일: 2026-12-01 (JST)
- 목표 플랫폼: macOS 14+, Apple Silicon (arm64)
- 배포 목표: GitHub Releases / 독립 실행형 DMG
- 상세 원문 이력: [WORK_LOG_HISTORY.md](WORK_LOG_HISTORY.md)

> 이 문서는 현재 상태와 다음 작업을 확인하는 기준 문서다. 기존 상세 연혁은 WORK_LOG_HISTORY.md에 원문 그대로 보존한다. 구현과 실제 검증은 구분하며, 근거 없는 성공 판정을 하지 않는다.

---

## 최신 상태 스냅샷 (2026-12-02 JST)

- PR #19, PR #20: 모두 main 병합 완료.
- 최신 main 커밋: `bcdbdf62bd5efec7ef63cb0e3e2f410568f8dc22` (PR #24 squash merge).
- 최신 main GitHub Actions Build #234 (Run ID `46817975837`): **SUCCESS**.
- 최신 ARM64 Artifact: `neulbo-media-info-arm64`, ID `15573408637`, 크기 4,493,999 bytes, SHA-256 `83af2ef49b2913a700db6ff2466da43a4a31761d4fca353fea7bd3a24d3e99b0`, 만료 2026-12-16 05:36 UTC.
- Build #234에서 XCTest 회귀 테스트, ARM64 빌드, 번들 MediaInfo 런타임, 합성 WAV 분석, Finder Services 번들 등록, 코드 서명 및 Artifact 업로드가 성공.
- **중요한 한계:** Build #211은 합성 WAV CI 테스트다. 사용자 ProRes MOV/MXF의 실제 정보창 표시, Finder 콜드 런치, 정보창 전면 표시를 검증한 결과가 아니다.
- 다음 우선순위는 Build #211 Artifact를 사용자 Mac에서 실제 Finder 우클릭으로 시험하는 것. ProRes 422 LT MOV의 General / Video / Audio / Other(Timecode) 분류, 단위 표시, RAW JSON 대조, 이어 실제 MXF 파일을 별도 검증한다.
- 아래의 과거 CI 대시보드/우선 과제 기록은 이 최신 스냅샷과 CHECKPOINT-2026-12-02-029를 기준으로 읽는다.

---

## 1. 제품 목표

**앱을 먼저 실행하지 않고 Finder에서 영상 파일을 우클릭해 미디어 정보 기능을 실행하면, 선택한 파일의 상세 정보창이 표시되어야 한다.**

목표 흐름:
1. Finder에서 미디어 파일 선택
2. 우클릭 또는 Services 메뉴에서 **미디어 정보 보기** 선택
3. macOS가 앱을 실행하거나 실행 중인 앱에 파일 전달
4. MediaInfo로 분석
5. 해당 파일의 정보창 표시

Finder-first 방향은 고정한다. 단순 드래그앤드롭 앱이나 앱을 먼저 실행해야 하는 구조로 목표를 축소하지 않는다.

### 초기 범위
- Apple Silicon arm64, macOS 14 이상
- Homebrew 설치가 필요 없는 독립 실행형 앱
- MediaInfo CLI와 필요한 비시스템 dylib를 앱에 포함
- GitHub Releases에서 DMG 배포, 초기 업데이트는 수동
- 공개 배포 전 Developer ID 서명, Hardened Runtime, notarization 검증

### 목표 기능
- Finder Services를 통한 단일/복수 파일 전달
- MediaInfo 기반 상세 정보 표시
- 여러 파일의 메타데이터 비교
- 공식 MediaInfo macOS 앱을 참고한 환경설정

---

## 2. 현재 상태 대시보드

| 영역 | 상태 | 근거 / 남은 검증 |
|---|---|---|
| SwiftUI 앱 기반 | 구현됨 / CI PASS | ARM64 빌드 성공 |
| Rust MediaInfo JSON core | 구현됨 / CI PASS / main 병합 | PR #12 squash merge `a16df176ae20a265234a911a75731dddbbed844e`; Rust strict CI 8 tests PASS 및 release build PASS; Swift FFI/실제 미디어 fixture 연결은 미완료 |
| 사용자 Mac Xcode Release ARM64 빌드 | PASS | 2026-11-30 로컬 xcodebuild 성공; 앱 번들 생성 및 후속 런타임 패키징 완료 |
| MediaInfo CLI 어댑터 | 구현됨 | JSON 분석 경로 및 원본 JSON 보존 확인 |
| CLI 및 dylib 번들링 | CI 및 최신 로컬 앱 PASS | 최신 로컬 Release 앱에서 v26.10, arm64, 서명 및 의존성 검증 성공; 합성 WAV 분석 PASS |
| Finder Services 등록 | 구현됨 / CI PASS | Info.plist NSServices 및 서비스 Provider 코드 확인. Finder 실제 메뉴 노출은 사용자 Mac에서 재확인 필요 |
| Finder 파일 전달 | 부분 PASS / GUI 재검증 필요 | MP4 한 건 전달 성공 보고. cold-launch, 복수 파일 및 새 foreground 코드 end-to-end 미검증 |
| 실제 테스트 미디어 파일 정보 표시 | PASS (사용자 보고) | 최신 로컬 Release 앱에서 사용자가 테스트 파일들을 열어 정보 표시 정상 확인; 구체적 포맷/파일 목록 및 Finder 실행 경로는 미기록 |
| MOV 분석 | 부분 PASS | 앱 6에서 별도 ProRes MOV 성공; 기존 문제 MOV는 미재검증 |
| CI ARM64 빌드 | PASS | 최신 main 커밋 `fc747a0` 기준 Actions #179 attempt 3 전체 성공 |
| CI 앱/내부 바이너리 서명 | PASS | Actions #179 attempt 3 앱 번들 및 서명 검증 성공. ad-hoc이며 Developer ID/notarization은 아님 |
| 최신 로컬 Release 앱 번들 서명 및 CLI smoke test | 로컬 PASS | 합성 WAV 메타데이터 assertion PASS; 최종 앱 ad-hoc strict deep signature PASS |
| 구형 Downloads 앱 1/2 | FAIL | CLI 해시 불일치, 서명 검증 실패, 종료 코드 137 |
| Downloads 앱 3/4 | 부분 PASS / 실행 FAIL | CLI 해시 및 서명은 PASS, --Version 실행은 종료 코드 137 |
| 다중 파일 비교 | 미구현 또는 미검증 | 공식 동작 조사 완료 |
| 환경설정 | 미구현 또는 미검증 | 공식 소스 기반 항목 조사 완료 |
| Developer ID / 공증 / DMG | 미완료 | 정식 배포 단계 |

### 현재 최우선 과제: Finder-first 실제 동작 검증

최신 main 커밋 `fc747a06dac5875ef258e1052fe9665927aee9ba`의 macOS Build Actions #179 (Run ID `46446888374`, attempt 3)은 **SUCCESS**다. ARM64 Release 빌드, MediaInfo 런타임 스테이징/검증, 합성 WAV 분석, Finder Services plist 검사, 앱 서명 검증 및 Artifact 업로드가 모두 통과했다.

- Artifact: `neulbo-media-info-arm64`
- Artifact ID: `15402021324`
- Artifact SHA-256: `e2ae068ce29d9480d1e27b5a04ded48191a14878952c77129d146af5715b3df3`
- Actions: https://github.com/neulbo00/neulbo-media-info/actions/runs/46446888374
- Artifact 만료: 2026-12-14 17:00:02 UTC

다음은 CI 추가 실행보다 사용자 Mac에서 이 Artifact를 설치해 실제 Finder 흐름을 확인하는 것이다. 앱을 완전히 종료한 상태의 단일 파일 cold-launch, 정보창 전면 표시, 앱 실행 상태의 단일 파일, 복수 파일 선택을 분리해 테스트한다. 기존 일본어 파일명 MOV/MP4/MXF 문제는 합성 파일 앱 6 CLI 직접 검사 6/6 PASS와 별개로, Finder Services → Swift JSON adapter → 정보창 표시까지 검증해야 한다.

과거 Actions #76 Artifact와 Downloads 앱 복사본 불일치 이슈는 앱 5/6의 CLI 해시·서명·실행 및 앱 6의 ProRes MOV CLI 검사로 원본 진단을 완료한 이력이다. 현재 최우선 과제로 남겨두지 않는다.
---

## 3. 기술 구성과 결정

### MediaInfo 런타임

확인된 Homebrew 의존성:
```text
mediainfo
 ├─ libmediainfo.0.dylib
 │   └─ libzen.0.dylib
 └─ macOS 시스템 라이브러리
```

앱 번들 목표 배치:
```text
Contents/
  MacOS/
  Info.plist
  Resources/
    mediainfo
  Frameworks/
    libmediainfo.0.dylib
    libzen.0.dylib
```

Mach-O load command 및 dylib install ID를 번들 기준으로 수정하는 스테이징 스크립트, 내부 바이너리 검증 및 앱 서명 스크립트가 저장소에 있다. Homebrew가 없는 Mac에서의 독립 실행은 별도 확인이 필요하다.

### Finder 연동

공식 MediaInfo macOS 앱의 Finder 연동 방식으로 `NSServices`가 확인되어 프로젝트도 이를 우선 사용한다. 현재 저장소에는 다음이 구현되어 있다.

- Info.plist Services 등록 및 `analyzeService` 메시지
- `NSApp.servicesProvider` 등록
- Finder가 전달한 파일 경로/URL 수신
- 앱 상태와 기존 분석 흐름으로 선택 파일 전달
- 일반 파일 열기 이벤트 보조 처리

서비스 등록이 번들에 있다는 사실만으로 Finder 메뉴 노출, 콜드 런치, 파일 전달 성공을 확정하지 않는다. 메뉴 위치와 표시 방식은 macOS 버전 및 서비스 설정에 따라 달라질 수 있다.

### 공식 MediaInfo 기능 조사

Compare 소스에서 확인:
- 파일별 열과 파일명 헤더
- 스트림 종류 및 번호를 기준으로 정렬된 필드
- 전체 / 다른 값만 / 동일한 값만 보기
- 값의 동일·상이 여부 표시
- 비교 열에서 개별 파일 제거

Preferences 소스에서 확인:
- 언어
- 기본 정보 보기 형식
- 텍스트 크기
- 캡션 표시(Content / Command / Stream)
- ADM 그래프 Track UID 표시
- ADM 그래프 Channel Format 표시

기본 보기 선택기가 구독 활성화 시 활성화되는 코드는 확인됐다. 모든 설정이 유료라고 단정하지 않으며, 실제 UI와 개별 유료 여부는 추가 확인한다.

---

## 4. 검증 기록

판정 기준:
- **PASS**: 해당 환경/절차에서 성공 확인
- **FAIL**: 해당 테스트 실패
- **BLOCKED**: 선행 조건이나 자료 부족
- **NOT TESTED**: 실행 검증 전
- **IMPLEMENTED**: 코드에 존재하나 실행 검증과 별개

### CI-076 — ARM64 빌드 및 패키징

- 날짜: 2026-11-29
- [GitHub Actions run #76](https://github.com/neulbo00/neulbo-media-info/actions/runs/46264058016)
- Run ID: `46264058016`
- 테스트 커밋: `22c6da876d8b311ecf939b022bc2d25322b493e1`
- Job ID: `141349987560`
- 결과: **PASS**
- Artifact: `neulbo-media-info-arm64`
- Artifact ID: `15311575361`
- Artifact SHA-256: `0cb6f224f3266a7a6ba9e8e0e9cc493ef50cd344d429ad54c448c249a910fd76`
- 내부 앱 ZIP SHA-256: `65a7015b2293829c14bb59f634513f59dede715fd7fbde7ce1928728a62d3e5a`
- 기록된 만료: 2026-12-13 12:48:16 UTC

통과 항목: ARM64 빌드, CLI/dylib 스테이징, 합성 WAV 분석, 앱 번들 메타데이터 및 Services 등록 검사, 내부 바이너리 및 앱 번들의 ad-hoc 서명 검증, Artifact 업로드.

한계: CI 통과는 실제 Finder UI 동작이나 사용자 Mac의 콜드 런치/파일 전달을 증명하지 않는다. ad-hoc 서명은 Developer ID 서명 및 notarization이 아니다.

### MAC-FINDER-001 — 사용자 Mac MP4 테스트

- 날짜: 2026-11-29
- 결과: **부분 PASS**
- Finder Services 실행, MP4 전달, 앱에서 해당 MP4 정보 표시 성공 보고.
- 한 건의 MP4 테스트이며 모든 포맷 및 복수 파일 검증은 아니다.

### MAC-MOV-001 — 특정 MOV 테스트

- 대상: `KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`
- 날짜: 2026-11-29
- 결과: **FAIL / 원인 미확정**
- 앱 알림: `MediaInfo returned an unreadable JSON report.`
- 파일명이 앱에 전달된 정황은 있으나 CLI stdout/stderr 및 종료 코드를 확보하지 못해 JSON 파싱 오류인지 확정되지 않았다.
- 이후 번들 CLI의 `--Version` 실행도 종료 코드 137로 종료됐다는 사용자 결과가 보고됐다. 현재는 파서보다 실행 파일/산출물 검증이 우선이다.

### MAC-MOV-BASELINE-001 — 별도 MOV의 Homebrew 기준 분석

- 날짜: 2026-11-29
- 대상: `/Volumes/tcAN_1TB/KOUGEI EXPO/SGNCL_S001_S001_T006_ISO1.MOV`
- 기존 MAC-MOV-001의 문제 파일(`KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`)과는 **서로 다른 파일**이다.
- 실행:
  `/opt/homebrew/bin/mediainfo --Output=JSON --Full --Language=raw "<대상 MOV>"`
- 결과: **PASS (Homebrew 기준 분석에 한함)**
  - MediaInfoLib 26.10
  - 종료 코드 0
  - JSON 9,260 bytes
  - stderr 비어 있음
  - Python JSON 파서 검증 PASS
  - General / Video / Audio / Other(Time code) 트랙 확인
- 주요 내용: QuickTime/MPEG-4, ProRes 422 LT 1920×1080 29.970 fps Interlaced TFF, PCM 2ch 48 kHz 24-bit, QuickTime Time Code 트랙.
- 증명하는 것: 이 별도 MOV는 Homebrew MediaInfo 26.10에서 정상 분석되고 유효한 JSON을 생성한다.
- 증명하지 않는 것: 기존 문제 MOV의 원인, 앱 번들 MediaInfo 실행 성공, Finder 전달 성공.
- 다음: 동일한 파일을 앱 번들 `Contents/Resources/mediainfo`로 분석해 Homebrew 결과와 비교한다. 이어 기존 문제 MOV도 같은 방식으로 별도 검사한다.

### MAC-MOV-BUNDLED-001 — 동일 MOV의 앱 번들 CLI 분석

- 날짜: 2026-11-29
- 앱: `~/Downloads/neulbo MEDIA INFO.app`
- CLI: `Contents/Resources/mediainfo`
- 대상: `/Volumes/tcAN_1TB/KOUGEI EXPO/SGNCL_S001_S001_T006_ISO1.MOV`
- 옵션: `--Output=JSON --Full --Language=raw`, `DYLD_LIBRARY_PATH` 제거
- 결과: **FAIL**
  - CLI 경로 및 실행 가능 여부 확인 단계 통과
  - MOV 분석 명령 종료 코드 137
  - stdout JSON 0 bytes
  - stderr 비어 있음
  - JSON 파싱 실패(빈 파일)
- 같은 파일·같은 옵션의 Homebrew MediaInfo 26.10 결과는 MAC-MOV-BASELINE-001에서 종료 코드 0, JSON 9,260 bytes로 PASS.
- 해석: 현재 Downloads 앱의 번들 CLI 실행/분석 경로에서 강제 종료가 재현된다. 종료 코드 137은 SIGKILL에 해당하지만, 이 기록만으로 메모리 부족, 서명/격리, 런타임 라이브러리 문제 중 원인을 특정할 수 없다.
- 주의: 이번 로그는 `--Version`도 호출했으나 해당 호출의 종료 코드를 별도로 저장하지 않았다. 이번 기록의 종료 코드 137은 MOV 분석 명령 직후 수집된 값으로 한정한다.
- CI의 기존 테스트는 합성 WAV smoke test이므로, 이 ProRes MOV의 번들 분석 성공을 보장하지 않는다.
- 다음: 번들 CLI의 `--Version` 단독 종료 상태, 코드 서명 검증, Mach-O 아키텍처/의존성, quarantine 속성을 독립적으로 수집한다. 동시에 Actions #76 원본 Artifact와 현재 Downloads 앱이 동일한 산출물인지 비교한다. 진단 전 보안 설정 해제나 서명 우회는 하지 않는다.

### SRC-REVIEW-001 — 현재 MediaInfo 결과 표시 코드 확인

- 날짜: 2026-11-29
- 확인 파일: `MediaInfoCLIInspector.swift`, `MediaModels.swift`, `ContentView.swift`
- 현재 동작:
  - CLI에 `--Output=JSON --Full --Language=raw` 옵션 전달.
  - `media.track` 배열을 읽고 각 트랙의 `@type`에 따라 General / Video / Audio / Text / Other로 분류.
  - `@type` 등 @로 시작하는 키를 제외한 나머지 필드를 문자열화해 이름순으로 화면에 표시.
  - 원본 JSON 전체를 pretty-printed 형태로 별도 보존하고 DisclosureGroup에서 열람 가능.
  - 화면은 파일 크기 / 엔진 / 스트림 수 요약 뒤 트랙별 2열 필드 그리드로 표시.
- 한계:
  - 현재는 P0/P1/P2 우선순위별 요약이 아니라 모든 필드를 이름순으로 나열하는 구조.
  - 필드 이름은 기계적으로 공백/대문자 변환하므로 MediaInfo 고유 용어의 가독성 개선 여지가 있다.
  - General / Video / Audio / Other 트랙의 실제 필드는 원본 JSON을 통해 보존되지만, 핵심 요약 카드나 사용자 지정 표시 순서는 아직 확인되지 않았다.
- 결정: 원본 JSON 보존은 유지한다. 향후 UI는 핵심 요약과 트랙별 상세를 분리하고, 전체 원본 정보는 계속 열람할 수 있게 설계한다. 구체적인 필드 우선순위는 여러 포맷의 실제 JSON을 대조한 뒤 확정한다.

### MAC-DUPLICATE-APPS-002 — Downloads 내 복수 앱 복사본 확인 및 재검증 필요

- 날짜: 2026-11-29
- 사용자의 `mdfind` 결과는 이름이 정확히 `neulbo MEDIA INFO.app`인 항목 하나만 반환했으나, Downloads 폴더 목록에는 다음 6개 복사본이 확인됨:
  - `neulbo MEDIA INFO.app` (2026-11-28 09:30)
  - `neulbo MEDIA INFO 2.app` (2026-11-28 09:30)
  - `neulbo MEDIA INFO 3.app` (2026-11-28 23:58)
  - `neulbo MEDIA INFO 4.app` (2026-11-29 01:16)
  - `neulbo MEDIA INFO 5.app` (2026-11-29 21:48)
  - `neulbo MEDIA INFO 6.app` (2026-11-29 23:01)
- 사용자가 다시 검사한 경로는 여전히 suffix 없는 `~/Downloads/neulbo MEDIA INFO.app`이며 이전과 같은 CLI SHA-256 `3620b142...`, 서명 FAIL, `--Version` 종료 코드 137을 재현함.
- `~/Desktop/neulbo MEDIA INFO.app`는 존재하지 않아 해당 경로 검사는 전부 실행되지 않음(종료 코드 127).
- 사용자가 앱 경로를 따옴표 없이 `~/Downloads/neulbo MEDIA INFO.app`로 실행했을 때 zsh가 경로를 공백 기준으로 분리하여 실패함. 경로에 공백이 있는 앱 실행은 반드시 전체 경로를 따옴표로 감싸거나 Finder에서 실행해야 함.
- 새로 설치/실행한 것으로 보이는 앱의 화면에서는 특정 MOV 분석 알림 `MediaInfo returned an unreadable JSON report.`가 표시됨. 다만 화면만으로 어떤 suffix 앱 복사본인지 식별할 수 없음.
- 판정: **실제 사용 중인 앱 복사본을 특정하지 못해 새 Artifact의 로컬 검증은 아직 BLOCKED.** 기존 suffix 없는 Downloads 앱의 실패 결과를 새 앱의 결과로 간주하지 않는다.
- 다음: Downloads 폴더의 여섯 복사본 각각에 대해 CLI SHA-256, strict signature, `--Version` 종료 코드를 일괄 수집한다. Actions #76/#90 CLI 기대 SHA-256은 `54bb57f5c77b32e0f6edb320cca09aab30859c4dd17cd001ca4509c48c29e73d`. 이 값과 일치하는 앱 복사본을 골라 그 앱에서 MOV를 재시험한다.
- 제품 UI 관찰: 메인 화면 및 현재 검사 결과 화면에 MediaInfo 엔진 버전이 표시되지 않는다. 버전 표시 개선은 실행 안정성/실제 Artifact 검증 이후 별도 UI 작업으로 검토한다.

### MAC-ARTIFACT-INSTALL-001 — 검증 Artifact 설치 경로 혼동 및 UI 버전 표시 확인

- 날짜: 2026-11-29
- 사용자가 새로 실행한 앱 화면 캡처 확인: 빈 라이브러리의 메인 화면이며 화면에 MediaInfo 엔진 버전 표시는 보이지 않음.
- 사용자가 이어서 실행한 첫 번째 터미널 진단은 계속 `~/Downloads/neulbo MEDIA INFO.app`을 대상으로 함. 따라서 이 결과는 이전 Downloads 앱의 CLI 해시 `3620b142...`, 서명 FAIL, 종료 코드 137을 다시 확인한 것이며 새 Actions Artifact의 상태를 검증한 결과가 아님.
- 두 번째 진단은 `~/Desktop/neulbo MEDIA INFO.app`을 대상으로 했으나 해당 경로에 앱이 없어 모든 검사에서 `No such file or directory` / 종료 코드 127. 이 결과는 새 Artifact의 실패가 아니라 지정한 경로에 앱이 없다는 뜻임.
- 정정: 이전 안내에서 Actions ZIP이 자동으로 사용자 Mac의 Desktop에 앱으로 설치/압축 해제된 것처럼 `~/Desktop/neulbo MEDIA INFO.app` 경로를 예시로 사용한 것은 부정확했음. ZIP 다운로드 및 macOS 설치 위치는 사용자가 수행한 단계에 따라 달라지므로 실제 앱 경로를 먼저 찾아야 함.- 현재 상태: 검증된 Actions #90 Artifact 앱의 로컬 CLI 실행/서명은 아직 검증되지 않음. 화면 캡처만으로 실행 중인 앱의 설치 경로나 번들 버전을 식별할 수 없음.
- 다음: Mac에서 Spotlight 메타데이터로 앱 복사본 위치를 검색하고, 결과 중 사용자가 실제 실행한 앱의 경로를 확정한 뒤 그 경로에 대해 CLI 해시/서명/버전을 확인. 별도로 UI의 버전 표시는 제품 요구사항인지 확인하고, 필요하면 About/Settings 또는 화면 하단에 엔진 버전을 명시하는 설계를 검토한다.
- 제품 방향(Finder 우클릭 → 미디어 정보 보기 → 정보창)은 변경하지 않는다.

### MAC-ARTIFACT-COMPARE-001 — Actions 원본 Artifact와 Downloads 앱 비교

- 날짜: 2026-11-29
- 사용자가 제공한 Downloads CLI SHA-256: `3620b142ffa57996e675c414f040b3018c9553a461b462a971a454d1e33bc2ca`.
- Actions #76 원본 Artifact(ID `15311575361`)를 GitHub에서 직접 다운로드해 검사.
  - Artifact ZIP SHA-256: `0cb6f224f3266a7a6ba9e8e0e9cc493ef50cd344d429ad54c448c249a910fd76` (GitHub API digest와 일치)
  - 내부 앱 ZIP SHA-256: `65a7015b2293829c14bb59f634513f59dede715fd7fbde7ce1928728a62d3e5a` (기존 기록과 일치)
  - CLI SHA-256: `54bb57f5c77b32e0f6edb320cca09aab30859c4dd17cd001ca4509c48c29e73d`.
  - `Contents/_CodeSignature/CodeResources`의 `Resources/mediainfo` SHA-256 seal이 실제 CLI SHA-256과 일치.
- Actions #76 job log 확인:
  - 세 번들 런타임 파일의 `codesign --verify --strict` 성공.
  - 번들 CLI가 MediaInfoLib v26.10을 출력.
  - 합성 WAV 분석 smoke test 성공.
  - 최종 앱 번들 `codesign --verify --deep --strict` 성공 후 ZIP 업로드.
- 최신 문서 커밋에 의해 실행된 Actions #90도 성공.
  - Artifact ID `15313629247`, GitHub API ZIP digest: `9f9b31815fe0e77ebd7735b82c2d7d5297a80f046a3d2595b442711c7dda25f5`.
  - 내부 앱 ZIP SHA-256: `60fb2b6ce9df02ccb9110b132ef1097ac339098aa5b6a6adffeda2cd1dc6cc16`.
  - CLI / libmediainfo / libzen / 앱 실행 파일 / CodeResources 해시가 #76 산출물과 모두 동일.
  - #90 로그에서도 런타임 서명 검증, CLI 버전, 합성 WAV 분석, 최종 앱 번들 서명 검증 및 업로드 성공.
- 핵심 비교:
  - 사용자 Downloads CLI 해시 `3620b142...` != Actions #76/#90 CLI 해시 `54bb57f5...`.
  - 따라서 현재 Downloads 앱의 CLI는 검증된 Actions #76/#90 산출물에 포함된 CLI와 동일하지 않다.
  - 이것은 현재 Downloads 앱이 Actions #76/#90에서 받은 동일한 앱이라는 주장을 배제한다. 단, 다른 이전 빌드/다운로드/로컬 변경 중 어느 경로인지는 아직 모른다.
- GitHub Releases API 조회 결과 공개 Release 목록은 비어 있음. 현재 배포 경로로 확인된 것은 Actions Artifacts임.
- 판정: **CI 원본 Artifact의 패키징·서명 검증 성공 확인. Downloads 앱과 CI 원본의 바이너리 불일치 확인.** 사용자의 앱에서 관측된 서명 오류 원인은 아직 Downloads 앱의 출처 및 전체 파일 비교가 남아 있어 최종 확정하지 않는다.
- 다음 단계: 사용자 Mac에서 Actions #90 또는 #76 Artifact를 별도 폴더에 풀어 CLI 해시와 `codesign --verify --deep --strict`를 확인하고, CLI 단독 `--Version` 실행. 그 후 해당 정확한 Artifact 앱으로 Finder Services 동작 및 MOV 분석을 재검증한다. 기존 Downloads 앱은 비교용으로 보존한다.

### MAC-CLI-SIGN-002 — 다운로드 앱 번들 CLI 상세 진단

- 날짜: 2026-11-29
- 대상: `~/Downloads/neulbo MEDIA INFO.app/Contents/Resources/mediainfo`
- 파일 형식: `Mach-O 64-bit executable arm64`
- `lipo -archs` 실행은 zsh에서 killed로 보고되어 결과를 얻지 못함.
- 단독 `mediainfo --Version`: zsh killed, 종료 코드 137.
- 서명 검증: `codesign --verify --strict --verbose=2` 결과 `invalid signature (code or signature have been modified)`, 종료 코드 1.
- 서명 상세: `Signature=adhoc`, `TeamIdentifier=not set`, `Sealed Resources=none`, `Info.plist=not bound`.
- `xattr -l`: 출력 없음(해당 CLI 파일에 표시되는 확장 속성 없음).
- 의존성: CoreFoundation 및 시스템 라이브러리, 번들 `@executable_path/../Frameworks/libmediainfo.0.dylib`, `libzen.0.dylib`를 참조. 출력된 install name은 번들 상대 경로로 구성되어 있음.
- SHA-256: `3620b142ffa57996e675c414f040b3018c9553a461b462a971a454d1e33bc2ca`.
- 판정: **다운로드된 앱의 번들 CLI 서명 무결성 검증 FAIL, 단독 실행 FAIL**.
- 주의: 이 결과만으로 서명 손상 시점(빌드, 패키징, 다운로드, 압축 해제, 후처리)이나 SIGKILL의 직접 원인을 확정할 수 없다. `lipo`가 killed된 현상도 별도 재현/환경 확인이 필요하다.
- 다음: CI #76 원본 Artifact를 별도 폴더에 새로 내려받아 앱 전체와 CLI/dylib의 서명 검증, SHA-256, `--Version`을 검사한다. 현재 Downloads 앱은 수정하거나 재서명하지 않고 비교 기준으로 보존한다. CLI뿐 아니라 두 dylib와 앱 번들 자체의 서명도 검사한다.

### MAC-SIGN-001 — Downloads 앱 서명 검사

- 경로: `~/Downloads/neulbo MEDIA INFO.app`
- 결과: **FAIL**
- `Contents/_CodeSignature` 없음
- 앱 번들 resource seal 검증 실패
- 번들 `mediainfo`, `libmediainfo.0.dylib`, `libzen.0.dylib` 서명 검증 실패
- Homebrew 원본 `/opt/homebrew/bin/mediainfo --Version`은 정상 실행
- 번들 CLI는 종료 코드 137로 종료된 결과 보고

CI #76의 성공 기록과 로컬 Downloads 앱의 결과가 다르다. 다운로드·압축 해제·복사 중 어느 단계에서 차이가 생겼는지는 미확정이다.

---

## 5. 주요 CI 실패와 수정

| 실행 | 문제 | 수정 / 결과 |
|---|---|---|
| #71 | `NSApplication.setServicesProvider` 컴파일 오류 | `NSApp.servicesProvider = self`로 수정 |
| #72 | Info.plist 필수 번들 메타데이터 누락 | CFBundleIdentifier 등 추가 |
| #72 후속 | 번들 및 Services 검증 부족 | CI 검사 강화 |
| #76 | 수정 반영 후 빌드 | ARM64 빌드, WAV smoke test, 서명 검증, Artifact 업로드 PASS |

상세 오류와 수정 과정은 [WORK_LOG_HISTORY.md](WORK_LOG_HISTORY.md)에 보존되어 있다.

---

## 6. 다음 작업 순서

### P0 — Finder-first 핵심 흐름 최종 검증
- 앱 6을 기준 앱으로 고정한다.
- Finder 우클릭/Services 메뉴에서 “미디어 정보 보기” 노출 여부 확인.
- 앱 종료 상태에서 서비스를 실행해 앱 자동 실행 및 선택 파일 정보창 표시 확인.
- 앱 실행 상태에서 다른 파일을 전달해 재검증.
- 복수 파일 선택 및 전달 확인.
- 로컬 디스크와 외장 디스크 파일을 각각 확인한다.

### P1 — 기존 문제 MOV 재검증
- 대상: `KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`.
- 앱 6의 번들 CLI로 stdout/stderr/종료 코드를 각각 저장.
- JSON 크기와 유효성, 최상위 구조를 확인.
- 가능하면 동일 파일을 Homebrew MediaInfo로도 분석해 비교한다.
- CLI 분석이 성공하면 앱 UI 표시까지 확인하고, 실패 원인이 확인된 경우에만 Swift 어댑터를 수정한다.
- 이미 성공한 별도 MOV 및 MP4 회귀 테스트를 유지한다.

### P2 — UI 및 정보 표시 개선
- 핵심 요약과 General / Video / Audio / Text / Other 상세를 구분.
- 전체 원본 MediaInfo 필드는 계속 보존하고 열람 가능하게 유지.
- MediaInfo 엔진 버전 및 앱 버전 표시 위치 설계/구현.
- 여러 실제 포맷의 JSON을 비교한 뒤 핵심 필드 순서를 확정한다.

### P3 — 기능 확장 및 호환성
- Compare 다중 파일 비교 구현 및 테스트.
- Preferences 범위 및 개별 기능의 유료 여부 확인.
- MP4/MOV/MXF/MTS 등 대표 포맷 테스트.
- 외장 저장장치 및 파일 접근 권한 테스트.

### P4 — 정식 배포
- Developer ID 서명
- Hardened Runtime
- Apple notarization
- DMG 제작 및 설치/실행 테스트
- GitHub Releases 공개

---

## 7. 작업 일지 운영 규칙

주요 작업마다 다음을 기록한다.
1. 목적 및 검증 가설
2. 환경( macOS / Xcode / 아키텍처 / 커밋 / 앱 빌드 )
3. 실행 명령 또는 재현 절차
4. 기대 결과
5. 실제 결과와 원문 오류
6. 판정(PASS / FAIL / BLOCKED / NOT TESTED)
7. 결과가 증명하는 것과 증명하지 않는 것
8. 다음 작업

GitHub 기록 원칙:
- 대화에서 정리한 것만으로 GitHub 반영 완료라고 말하지 않는다.
- 실제 쓰기 및 커밋 결과를 확인한 뒤에만 반영 완료라고 보고한다.
- 코드 변경과 문서 변경을 구분한다.
- 실패 기록은 지우거나 성공으로 바꾸지 않고 재시험 결과를 별도 추가한다.
- 새 대화는 이 문서의 현재 상태와 다음 작업을 기준으로 이어간다.
- Finder 우클릭 → 미디어 정보창이라는 제품 방향을 임의로 바꾸지 않는다.

---

## 8. 현재 재개 지점

**최신 main은 CI 및 Artifact 생성까지 PASS. 다음 작업은 사용자 Mac에서 Finder-first GUI end-to-end 검증이다.**

1. Actions #179 Artifact `15402021324`를 내려받아 압축을 풀고, 새 앱을 별도 위치에 보관한다. 기존 Downloads 앱 복사본을 덮어쓰거나 삭제하지 않는다.
2. 앱을 완전히 종료한 상태에서 Finder 우클릭 → **미디어 정보 보기**를 실행해 앱 cold launch, 파일 전달, 정보창 전면 표시를 확인한다.
3. 앱이 이미 실행된 상태에서도 단일 파일을 실행하고, 이어 여러 파일을 선택해 전달 결과를 별도 확인한다.
4. 합성 MOV/MP4/MXF 및 일본어 파일명 fixture 6개는 앱 6 CLI 직접 분석 6/6 PASS 이력이 있다. 동일 파일을 Finder Services로 실행해 정보창 표시까지 검증한다.
5. 실제 오류가 보고된 촬영 원본 파일은 합성 fixture와 분리해 재검증한다. 오류가 재현되면 새 진단 코드가 표시하는 exit code/stderr/JSON 오류를 수집한다.

Finder 전면 표시 코드는 PR #16으로 main에 병합됐고 CI PASS지만, 실제 GUI 결과가 확인되기 전까지 해결 완료로 판정하지 않는다.

### MAC-CLI-COPIES-003 — Downloads 복수 앱의 CLI 무결성 및 실행 비교

- 날짜: 2026-11-29
- 사용자가 Downloads 내 6개 앱 복사본을 대상으로 CLI SHA-256, strict signature, `--Version`을 일괄 검사함.
- Actions #76/#90에서 확인된 기대 CLI SHA-256: `54bb57f5c77b32e0f6edb320cca09aab30859c4dd17cd001ca4509c48c29e73d`.
- 결과:
  - `neulbo MEDIA INFO.app`: SHA-256 `3620b142...` 불일치, 서명 FAIL, `--Version` 종료 코드 137.
  - `neulbo MEDIA INFO 2.app`: SHA-256 `3620b142...` 불일치, 서명 FAIL, `--Version` 종료 코드 137.
  - `neulbo MEDIA INFO 3.app`: 기대 SHA-256 일치, 서명 PASS, 그러나 `--Version` 종료 코드 137.
  - `neulbo MEDIA INFO 4.app`: 기대 SHA-256 일치, 서명 PASS, 그러나 `--Version` 종료 코드 137.
  - `neulbo MEDIA INFO 5.app`: 기대 SHA-256 일치, 서명 PASS, `MediaInfoLib - v26.10` 출력, 종료 코드 0.
  - `neulbo MEDIA INFO 6.app`: 기대 SHA-256 일치, 서명 PASS, `MediaInfoLib - v26.10` 출력, 종료 코드 0.
- 판정: **앱 5와 앱 6의 번들 CLI는 해당 사용자 Mac에서 무결성 검사 및 단독 버전 실행 PASS.** 앱 3과 앱 4는 파일 해시와 서명 검증은 통과하지만 단독 실행이 실패했으므로 정상으로 분류하지 않는다.
- 중요한 해석: 동일한 CLI SHA-256과 동일한 서명 검증 결과를 가진 앱 3/4와 앱 5/6에서 실행 결과가 다르다. 따라서 실행 차이는 CLI 바이너리 자체의 내용 차이만으로 설명되지 않는다. 앱 번들의 나머지 파일, 확장 속성, 압축 해제/복사 과정, 실행 환경 또는 검사 시점의 외부 요인을 추가로 비교해야 한다. 현재 결과만으로 원인을 확정하지 않는다.
- 다음: 앱 6을 기준 앱으로 사용하되 기존 복사본은 삭제하지 않는다. 앱 6의 동일 MOV 분석 결과(stdout JSON 크기, stderr, 종료 코드, JSON 유효성)를 확인한다. 이어 앱 5/6 전체 번들 서명과 앱 실행/Finder Services를 검증한다. 앱 3/4와의 차이를 찾기 위해 필요하면 앱 번들 전체 manifest 및 xattr를 비교한다.
- 사용자 경로 혼동 방지: 경로에 공백이 있으므로 터미널 명령에서 앱 경로를 반드시 따옴표로 감싼다.


### MAC-MOV-APP6-001 — 검증된 앱 6에서 ProRes MOV 분석 성공

- 날짜: 2026-11-29
- 대상 앱: `~/Downloads/neulbo MEDIA INFO 6.app`
- CLI: `Contents/Resources/mediainfo`
- 대상 파일: `/Volumes/tcAN_1TB/KOUGEI EXPO/SGNCL_S001_S001_T006_ISO1.MOV`
- 사용자 Mac 실행 결과:
  - 앱 전체 `codesign --verify --deep --strict --verbose=2`: PASS, 종료 코드 0. `valid on disk`, `satisfies its Designated Requirement` 확인.
  - CLI `--Version`: MediaInfoLib v26.10, 종료 코드 0.
  - CLI 분석 옵션: `--Output=JSON --Full --Language=raw`, `DYLD_LIBRARY_PATH` 제거.
  - 분석 종료 코드 0.
  - stdout JSON 크기 9,260 bytes.
  - stderr 비어 있음.
  - Python JSON parser: PASS.
- 판정: **앱 6의 번들 MediaInfo는 사용자 Mac에서 정상 실행되며, 이 ProRes MOV 파일을 유효한 JSON으로 분석함.**
- 비교: 이전 동일 파일 테스트에서 앱 6이 아닌 구형/다른 복사본은 번들 CLI 실행 실패(137)가 확인되었음. Homebrew 기준 분석도 9,260 bytes JSON으로 PASS. 앱 6의 결과가 Homebrew baseline과 동일 크기이며 정상 JSON임을 확인.
- 증명 범위: 해당 앱 6, 해당 MOV, 해당 사용자 Mac 환경의 CLI 분석 성공. 앱 UI의 JSON 처리/표시, 기존에 오류가 났던 별도 MOV(`KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`), Finder 콜드 런치 및 서비스 동작까지 성공했다는 뜻은 아님.
- 다음: 앱 6을 실행 대상으로 고정해 Finder Services가 실제로 이 앱에 연결되는지 확인하고, 기존 문제 MOV도 동일 CLI로 독립 분석한다. 이후 UI에서 분석 결과 표시까지 확인한다. 사용자의 로컬 디스크/외장 볼륨에 대한 접근은 현재 대화 도구에서 직접 보장되지 않으므로 해당 로컬 검증은 사용자 실행 결과가 필요하다.

### CHECKPOINT-2026-11-29-001 — 중간 진행 점검 및 상태 대시보드 정정

- 기준: 2026-11-29 (JST), main 브랜치.
- 목적: 이전 대시보드가 앱 6의 최신 검증 결과를 반영하지 못하고 있던 부분을 정정하고, 완료/부분 완료/미검증/미구현 작업을 구분한다.
- 확인한 기준 문서: `docs/WORK_LOG.md` 및 `docs/WORK_LOG_HISTORY.md`.
- 확인된 완료 사항:
  - Actions #76 및 #90의 ARM64 빌드, 번들 런타임 스테이징, 합성 WAV smoke test, ad-hoc 서명 검증 및 Artifact 업로드 성공.
  - Downloads 앱 5/6의 번들 CLI 해시 및 서명 검증 PASS, `--Version` 실행 PASS.
  - 앱 6 전체 앱 번들 `codesign --verify --deep --strict` PASS.
  - 앱 6 번들 MediaInfo v26.10 실행 PASS.
  - 앱 6에서 별도 ProRes MOV `SGNCL_S001_S001_T006_ISO1.MOV` 분석 PASS: 종료 코드 0, JSON 9,260 bytes, stderr empty, JSON parser PASS.
  - Finder Services를 통한 MP4 한 건의 파일 전달 및 앱 정보 표시 성공 보고.
- 부분 완료 및 미해결:
  - Finder Services 구현은 확인됐으나 메뉴 노출, 앱 종료 상태 cold-launch, 복수 파일 전달은 최종 검증 전.
  - 기존 오류 MOV `KOUGEI EXPO_DAY1_05高校生花イケパフォーマンス PGM.MOV`는 앱 6 CLI로 재검증하지 않았으므로 해결 판정 금지.
  - MP4 표시 성공은 한 파일에 한정된다.
- 미구현 또는 미검증:
  - Compare, Preferences, 다중 포맷 회귀 테스트, 엔진/앱 버전 UI 표시.
  - Developer ID, Hardened Runtime, notarization, DMG 및 공개 Release.
- 구형 앱 복사본 주의:
  - 앱 1/2는 CLI 해시 불일치 및 서명/실행 FAIL.
  - 앱 3/4는 CLI 해시 및 서명 PASS이나 실행 종료 코드 137.
  - 앱 5/6은 CLI 해시, 서명, 버전 실행 PASS. 앱 6을 기준 앱으로 고정한다.
  - 복사본을 삭제하거나 동일 앱으로 간주하지 않는다.
- 우선순위 갱신:
  1. 앱 6 기준 Finder 메뉴/콜드 런치/복수 파일 전달 검증.
  2. 기존 문제 MOV를 앱 6으로 독립 재검증.
  3. UI 요약/상세/엔진 버전 표시 개선.
  4. Compare 및 Preferences 구현, 대표 포맷 호환성 테스트.
  5. Developer ID 서명, notarization, DMG 및 GitHub Release.
- 해석 제한: 별도 MOV 한 건의 CLI 성공은 앱 UI 표시나 기존 오류 MOV의 성공을 증명하지 않는다. Finder MP4 한 건의 성공은 cold-launch 및 복수 파일 처리를 증명하지 않는다.


### REVIEW-UNICODE-FILENAME-001 — 한글/일본어 파일명 처리 코드 검토

- 날짜: 2026-11-29
- 목적: Finder Services 및 MediaInfo CLI 실행 경로에서 한글/일본어/공백 포함 파일명이 손실되거나 분리될 가능성을 코드 기준으로 검토.
- 확인 파일:
  - `Sources/NeulboMediaInfo/MediaInfoAppDelegate.swift`
  - `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
  - `Sources/NeulboMediaInfo/MediaModels.swift`
  - `Sources/NeulboMediaInfo/Info.plist`
- 코드 확인:
  - Finder의 `openFiles` 문자열 경로를 `URL(fileURLWithPath:)`로 변환.
  - NSServices pasteboard의 `NSFilenamesPboardType` 문자열 경로를 URL로 변환.
  - 대체 경로로 file URL 객체를 읽는 처리도 존재.
  - MediaInfo CLI 실행 시 `Process.arguments` 배열의 마지막 인자로 `fileURL.path`를 별도 전달.
  - 경로를 shell command 문자열로 이어 붙이거나 shell quoting을 직접 수행하지 않음.
- 판단: **현재 구현 구조는 한글/일본어 및 공백이 포함된 경로를 처리할 수 있는 일반적인 Foundation/Process 방식이다. 코드상 명백한 ASCII 전용 처리나 공백 분리 문제는 발견하지 못함.**
- 검증 한계: 실제 macOS Finder Services → 앱 전달 → MediaInfo CLI 분석까지 다국어 파일명으로 실행한 테스트 결과는 아직 없다. 따라서 기능 PASS로 판정하지 않는다.
- 후속 테스트 파일명 예:
  - `영상_테스트.mp4`
  - `방송素材_東京ロケ.mov`
  - `高校生花イケパフォーマンス.MOV`
  - `2026年11月29日_촬영본 01.mp4`
  - `한글_日本語_English 混合 파일.mov`
- 테스트 절차:
  1. 위와 같은 이름의 실제 미디어 파일을 준비하거나 복사본을 생성한다.
  2. Finder에서 각 파일을 우클릭해 “미디어 정보 보기”를 실행한다.
  3. 앱이 받은 파일명/경로가 원본과 일치하는지 확인한다.
  4. MediaInfo 분석 결과가 정상 표시되는지 확인한다.
  5. 공백 및 괄호/대괄호 등 기호가 포함된 파일명도 확인한다.
- 판정: **CODE REVIEW PASS / END-TO-END TEST NOT TESTED**.
- 다음: 앱 6 기준 Finder 검증에서 다국어 파일명 테스트를 P0 회귀 항목으로 포함한다. Finder 메뉴 전달 실패와 CLI 분석 실패를 분리해 기록한다.


### BUG-UNICODE-FILENAME-001 — Finder에서 일본어 파일명 MOV/MP4 분석 오류 보고

- 날짜: 2026-11-29
- 사용자 실제 테스트 보고: 일본어 파일명을 가진 파일을 Finder에서 우클릭해 서비스 실행했을 때 `.mov`와 `.mp4` 모두 오류가 발생함.
- 상태: **재현 보고 접수 / 원인 미확정 / 미해결**.
- 기존 `REVIEW-UNICODE-FILENAME-001`의 코드 구조 검토만으로 유니코드 파일명 호환성을 추정한 판단은 실제 테스트 결과에 의해 보류한다. 코드 리뷰 PASS는 end-to-end 호환성 PASS를 의미하지 않는다.
- 현재 조사 후보:
  1. Finder Services pasteboard에서 전달되는 경로 문자열 및 파일 URL 처리.
  2. macOS 파일명 유니코드 정규화(NFC/NFD)와 URL/path 비교 또는 접근.
  3. 보안 범위 접근 및 파일 읽기 권한.
  4. MediaInfo CLI 실행/출력 및 JSON 파싱.
- 코드에서 확인한 진단 한계: `MediaInfoCLIInspector.run`이 `standardError = FileHandle.nullDevice`로 설정해 CLI stderr를 버리고 있음. CLI 종료 코드가 0이 아닌 경우에도 실제 오류 메시지를 앱에서 확인할 수 없음.
- 아직 확보되지 않은 정보:
  - 앱에 표시된 정확한 오류 문구/스크린샷.
  - 파일명에 ASCII 외 문자가 포함된 동일 파일을 ASCII 이름으로 변경했을 때 성공하는지 여부.
  - Finder Services 외 앱의 파일 선택창으로 같은 파일을 열었을 때의 결과.
  - Finder에서 받은 원본 경로 문자열 및 CLI stderr/종료 코드.
- 다음 진단:
  1. 사용자에게 오류창의 정확한 문구 또는 스크린샷을 요청한다.
  2. 동일한 파일 자체를 ASCII 파일명으로 변경해 Finder Services를 다시 실행하고 결과를 비교한다. 파일 내용은 변경하지 않는다.
  3. 가능하면 앱의 파일 선택창에서도 일본어 파일명을 테스트해 Finder 경로 전달 문제와 CLI 분석 문제를 분리한다.
  4. 코드에서 stderr 캡처와 경로 진단 로그를 추가하는 방안을 검토한다. 원인 확인 전 무작정 파일명 변환/정규화나 경로 수정은 적용하지 않는다.
- 테스트 범위: 사용자 보고상 일본어 파일명, MOV 및 MP4 모두 오류. 정확한 에러 내용과 동일 파일 ASCII 이름 비교 전까지 유니코드 경로 문제로 단정하지 않는다.


### BUG-MULTIFORMAT-JSON-001 — 앱 6에서 MOV/MP4/MXF 리포트 오류 추가 보고

- 날짜: 2026-11-29
- 기준 앱: 사용자 Downloads의 `neulbo MEDIA INFO 6.app`.
- 사용자 추가 보고:
  - 일본어 파일명을 가진 MOV 및 MP4를 Finder 우클릭 서비스로 실행하면 오류.
  - MXF 파일도 JSON 파일 리포트 생성/표시 단계에서 오류가 발생한다고 보고.
  - 첨부 한도 초과로 오류 화면/로그 파일 추가 첨부는 현재 불가.
- 상태: **앱 6에서 복수 확장자 오류 보고 접수 / 원인 미확정 / 미해결**.
- 중요 해석: MXF 오류까지 추가되었으므로 현재 문제를 일본어 파일명/유니코드 경로 문제 하나로 한정하지 않는다. Finder 파일 전달, 파일 접근 권한, MediaInfo CLI 분석, CLI stdout/stderr, JSON 파싱 및 UI 반영을 분리해서 조사해야 한다.
- 저장소 코드 재확인:
  - `MediaInfoCLIInspector.inspect`는 MediaInfo stdout을 UTF-8 문자열로 읽고 JSONSerialization으로 파싱한다.
  - JSON root가 dictionary이고 `media` dictionary 및 `track` array가 모두 있어야 정상 처리한다. 하나라도 없으면 `invalidEngineOutput`로 처리한다.
  - `run`은 CLI stderr를 `FileHandle.nullDevice`로 보내므로 실제 MediaInfo 오류 메시지를 버린다.
  - CLI 종료 코드가 0이 아니면 종료 코드만 `engineFailed`로 전달한다.
  - 현재 앱 코드 경로는 JSON 파일을 디스크에 저장하는 것이 아니라 CLI stdout의 JSON을 메모리에서 파싱하고 UI의 raw metadata로 표시한다. 사용자 표현의 'JSON 파일 리포트 작성'은 현재 코드상 저장 동작과 동일하다고 단정하지 않는다.
- 현재 확인된 사실과 미확인 사항:
  - 앱 6 번들 CLI가 특정 ProRes MOV 한 건을 분석해 정상 JSON(9,260 bytes)을 출력한 과거 검증은 유효하다.
  - 그 성공은 모든 MOV/MP4/MXF 파일의 성공을 의미하지 않는다.
  - 오류가 난 각 파일에 대해 앱 6 CLI의 exit code, stdout byte 수, stderr, JSON 파싱 결과는 아직 확보되지 않았다.
  - 동일 파일을 ASCII 파일명으로 바꿨을 때 결과가 달라지는지도 미확인.
- 다음 진단 우선순위:
  1. stderr를 버리지 않도록 캡처하고 exit code/stdout byte 수/JSON root key 및 track 존재 여부를 기록하는 진단 빌드를 준비한다.
  2. 오류 파일을 앱 6 번들 CLI로 직접 실행해 Finder 서비스 경로 전달 문제와 CLI/JSON 문제를 분리한다.
  3. MOV, MP4, MXF 각각 실제 샘플 결과를 기준으로 JSON 구조 처리의 적정성을 확인한다.
  4. 원인 증거가 확보되기 전 파일명 정규화, JSON adapter 완화, MediaInfo 엔진 교체 등 임의 수정은 하지 않는다.
- 판정: **APP 6 MULTI-FORMAT ERROR REPORTED / ROOT CAUSE NOT IDENTIFIED**.


### TEST-FIXTURES-APP6-001 — MOV/MP4/MXF 및 일본어 파일명 합성 테스트 세트 생성

- 날짜: 2026-11-29
- 목적: 사용자 앱 6에서 발생한 일본어 파일명 MOV/MP4 및 MXF JSON 리포트 오류를 첨부 제한 없이 재현/분리 진단하기 위한 최소 테스트 세트 준비.
- 생성 파일(모두 FFmpeg 합성 2초 영상):
  - 일본어 이름 MOV: ProRes 422 HQ + PCM 16-bit.
  - 일본어 이름 MP4: H.264 + AAC.
  - 일본어 이름 MXF: MXF OP1a, MPEG-2 4:2:2 + PCM 16-bit.
  - 각 포맷의 ASCII 파일명 대조군 3개.
- 생성 환경 사전 검증:
  - FFprobe로 6개 파일 모두 컨테이너/스트림 인식 성공.
  - MOV: 2.0s, ProRes video + PCM audio.
  - MP4: 2.0s, H.264 video + AAC audio.
  - MXF: 2.0s, MPEG-2 video + PCM audio.
  - 각 일본어/ASCII 파일명 쌍은 같은 파일 내용으로 파일명만 다르게 구성.
  - 테스트 스크립트 Bash syntax PASS, ZIP integrity PASS.
- 제공 ZIP: `media-info-test-fixtures.zip` (4.4 MB), SHA-256 `fdc4d0d6d20cd3d6b447baa772c2530ae91bed8f432c11e498b6c8eb97b69c7b`.
- 포함 실행 스크립트: `run_app6_test.sh`. 사용자의 앱 6 번들 CLI를 직접 호출해 각 파일별 exit code, stdout byte 수, stderr 및 JSON `media.track` 유효성을 출력하도록 구성.
- 검증 한계: 현재 작업 실행 환경은 Linux이며 macOS 앱 6/번들 MediaInfo CLI를 실행할 수 없다. 따라서 현재 PASS는 **파일 생성/컨테이너 유효성/스크립트 구문/ZIP 무결성**에 한정한다. 앱 6 MediaInfo JSON 분석 검증은 아직 실행되지 않았으며 PASS로 기록하지 않는다.
- 다음 단계: 앱 6 CLI 직접 검사는 `MAC-CLI-FIXTURE-001`에서 6/6 PASS로 완료됐다. 동일한 6개 파일을 Finder 우클릭으로 실행해 CLI 직접 검사와 Finder Services/UI 경로를 비교한다.
- 판정: **FIXTURE GENERATION PASS / FFMPEG PROBE PASS / APP6 CLI TEST PASS (6/6)**.


### MAC-CLI-FIXTURE-001 — 앱 6 번들 CLI의 MOV/MP4/MXF 및 일본어 파일명 6종 직접 분석

- 날짜: 2026-11-29
- 기준 앱: `~/Downloads/neulbo MEDIA INFO 6.app`
- 테스트 세트: `media-info-test-fixtures.zip`에 포함된 합성 미디어 6개.
- 사용자 실행 명령:
  ```bash
  cd ~/Downloads/media-info-test-fixtures
  ./run_app6_test.sh "$HOME/Downloads/neulbo MEDIA INFO 6.app"
  ```
- 사용자 Mac에서 확인된 결과:
  - `ASCII_MOV_test.mov`: PASS, exit 0, stdout 5,521 bytes, General/Video/Audio.
  - `日本語ファイル名_撮影テスト.mov`: PASS, exit 0, stdout 5,625 bytes, General/Video/Audio.
  - `ASCII_MP4_test.mp4`: PASS, exit 0, stdout 7,376 bytes, General/Video/Audio.
  - `日本語ファイル名_確認テスト.mp4`: PASS, exit 0, stdout 7,480 bytes, General/Video/Audio.
  - `ASCII_MXF_test.mxf`: PASS, exit 0, stdout 8,522 bytes, General/Video/Audio/Other×3.
  - `日本語ファイル名_放送素材テスト.mxf`: PASS, exit 0, stdout 8,650 bytes, General/Video/Audio/Other×3.
  - 최종 결과: **6/6 PASS, 0 FAIL**.
- 판정: **APP 6 BUNDLED MEDIainfo CLI DIRECT TEST PASS**. 세 포맷(MOV/MP4/MXF) 모두 유효한 JSON 및 비어 있지 않은 `media.track` 구조를 반환했고, 일본어 파일명도 직접 CLI 분석에서 정상 처리됐다.
- 이 결과가 증명하는 것:
  - 앱 6 번들 MediaInfo CLI는 위 6개 합성 파일을 모두 정상 분석했다.
  - 해당 파일명과 포맷 조합에서 CLI 실행/JSON 출력/기본 track 구조 검사가 통과했다.
  - 이 테스트 세트에 대해서는 일본어 파일명 자체가 CLI 실패 원인이 아니다.
- 이 결과가 증명하지 않는 것:
  - Finder Services의 pasteboard 파일 전달, 메뉴 노출, 앱 cold launch.
  - Finder에서 전달된 실제 파일 URL/보안 접근 권한.  - 앱 내부 Swift JSON 어댑터 및 정보창 렌더링.
  - 이전에 오류가 보고된 실제 촬영 원본 MOV/MP4/MXF의 분석 성공.
  - 복수 파일 선택/비교 기능.
- 해석 및 후속:
  - 기존 오류 보고를 해결 완료로 닫지 않는다. 합성 파일 CLI 직접 검사가 통과했으므로 다음은 동일 6개 파일을 Finder 우클릭 **미디어 정보 보기**로 실행해 서비스 전달부터 정보창 표시까지 검증한다.
  - Finder 테스트는 우선 앱 6을 종료한 상태에서 단일 파일로 cold launch를 확인하고, 이어 앱 실행 상태 및 복수 파일 전달을 별도로 확인한다.
  - 실제 원본 오류 파일은 합성 fixture와 별개로 재검증한다.
  - 현재 결과만으로 Swift 코드 변경은 하지 않는다.



### FIX-MEDIAINFO-DIAGNOSTICS-001 — MediaInfo 실행/JSON 오류 진단 개선안

- 날짜: 2026-11-30 (JST)
- 작업 기준: GitHub `main`의 Finder Services 구현 및 Info.plist를 보존하는 별도 브랜치 `fix/mediainfo-json-diagnostics`.
- 브랜치 생성 및 코드 수정은 완료했으며, macOS CI 및 사용자 Mac 실행 검증은 아직 대기 중이다.
- 변경 파일:
  - `Sources/NeulboMediaInfo/MediaInspecting.swift`
  - `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
- 수정 내용:
  1. MediaInfo stderr를 더 이상 버리지 않고 캡처한다.
  2. stdout과 stderr 파이프를 동시에 읽어 stderr 버퍼가 가득 찰 때 발생할 수 있는 프로세스 교착을 방지한다.
  3. CLI 비정상 종료 시 exit code, stderr 진단 내용(최대 1,200자), stderr가 비어 있을 때 stdout byte 수를 오류 메시지에 포함한다.
  4. UTF-8 BOM 및 앞뒤 공백/개행을 제거한 뒤 JSON을 파싱한다.
  5. 빈 stdout, UTF-8 디코딩 실패, JSON 파싱 실패, JSON root 형식 오류, media 객체 누락, 비어 있거나 잘못된 track 배열을 구분해 오류 메시지를 제공한다.
  6. Finder/파일 선택창에서 전달된 file URL을 검사하고 standardizedFileURL을 기준으로 읽기 확인, CLI 인자 및 파일 크기 조회를 일관되게 수행한다. shell command 문자열로 경로를 조합하지 않는다.
  7. 파싱된 track에 인식 가능한 스트림이 하나도 없는 경우도 별도 진단한다.
- 보존 확인:
  - `MediaInfoAppDelegate.swift`의 `NSApp.servicesProvider`, `analyzeService`, Finder pasteboard 수신 로직은 수정하지 않았다.
  - `Info.plist`의 `NSServices` 등록과 메뉴 이름 `미디어 정보 보기`는 수정하지 않았다.
  - `project.yml`의 기존 XcodeGen/Info.plist 연결도 변경하지 않았다.
- 검증 상태:

- CI 수정 이력:
  - 최초 PR 빌드 Run ID `46431550087`: **FAIL**. 원인은 `MediaStream`의 호환 initializer를 추가하면서 새 메타데이터용 전체 initializer를 다시 선언하지 않아 CLI parser의 호출 인자와 일치하지 않은 것.
  - 전체 필드를 받는 initializer를 복구한 수정 commit: `feec2181f5ead07e74149c814d521739b0deb585`.
  - 수정 HEAD의 macOS Build Run ID `46431931346`: 조회 시점 **PENDING**. 완료 전 PASS로 간주하지 않음.
  - 코드 변경 및 별도 브랜치 기록: 완료.
  - macOS ARM64 Release 빌드: CI 대기.
  - 기존 합성 MOV/MP4/MXF 6개 회귀 테스트: CI/사용자 Mac 재검증 대기.
  - Finder Services 콜드 런치/메뉴/복수 파일 end-to-end: 미검증.
- 주의:
  - 이번 변경은 실패 원인을 화면에 드러내기 위한 진단 개선이며, 기존 오류의 근본 원인을 이미 해결했다는 뜻은 아니다.
  - 현재 로컬 main은 이전 점검에서 origin/main보다 44개 커밋 뒤처지고 로컬 수정 및 미추적 파일이 존재했다. 이 브랜치는 GitHub main에서 시작했으며, 로컬 변경을 덮어쓰거나 자동 병합하지 않았다.
  - 로컬 수정 사항은 별도 백업/차이 검토 후 필요한 부분만 이 브랜치에 통합한다. Finder Services 구현을 대체하는 로컬 AppDelegate 구조는 채택하지 않는다.
- 다음:
  1. Pull Request의 macOS ARM64 CI 빌드 결과 확인.
  2. CI 실패 시 로그를 확인하고 수정.
  3. 사용자 Mac에서 새 빌드를 실행해 실제 오류 메시지(stderr/JSON 진단)를 수집.
  4. 확보한 실제 오류에 근거해 근본 원인을 수정하고 Finder end-to-end 회귀 테스트.
- 판정: **DIAGNOSTIC PATCH PREPARED / BUILD AND RUNTIME VERIFICATION PENDING**.


### CI-DIAGNOSTICS-001 — MediaInfo 진단 수정 빌드 및 패키징 검증

- 날짜: 2026-11-30 (JST)
- PR: [#1 Improve MediaInfo error diagnostics and JSON validation](https://github.com/neulbo00/neulbo-media-info/pull/1)
- 최종 코드 커밋: `be1b45d463b3d448dd013bf4817b22b72f099428`.
- CI 기록:
  - Actions #103 / Run ID `46279223080`: **FAIL**. 첫 코드 작성 시 Swift 문자열 보간 escape가 잘못되어 컴파일 오류가 발생했다. 이 실패는 숨기지 않고 기록한다.
  - Actions #104 / Run ID `46279301495`: **PASS**. 보간 오류 수정 이후 ARM64 Release 빌드, MediaInfo 런타임 스테이징/검증, 합성 WAV smoke test, Info.plist Services 검사, 앱 ad-hoc 서명 검증 및 Artifact 업로드 성공. 단, 이 실행은 pipe capture 동기화 helper를 추가하기 전 커밋을 빌드했다.
  - Actions #105 / Run ID `46279449499`: **PASS**. 최종 커밋 `be1b45d` 기준 ARM64 Release 빌드와 위의 런타임/Services/서명/Artifact 전체 단계 성공.
- Actions #105 Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15317332392`
  - ZIP SHA-256: `80cf52cada8cb79d809ed650300c7f0e367d4c8db3eecd1f832958ca1c51283e`
  - 만료 예정: 2026-12-13 15:37 UTC.
- 검증 범위:
  - 최종 코드의 macOS ARM64 Release compile/build: **PASS**.
  - 앱 번들 내 MediaInfo CLI/dylib stage 및 verify: **PASS**.
  - 기존 합성 WAV CLI smoke test: **PASS**.
  - Info.plist NSServices 메뉴 및 메시지 등록 검사: **PASS**.
  - 앱 ad-hoc 서명 검증 및 Artifact 업로드: **PASS**.
- 아직 검증하지 않은 항목:
  - Swift JSON 어댑터에 대한 MOV/MP4/MXF 6개 fixture 전체 테스트.
  - 사용자 Mac에서의 앱 UI 정보 표시.
  - Finder Services 메뉴 노출, cold launch, 복수 파일 전달 및 실제 원본 파일 end-to-end.
- 판정: **FINAL BRANCH BUILD AND PACKAGING PASS / MEDIA UI AND FINDER END-TO-END PENDING**.
- 다음: 최종 Artifact를 사용자 Mac에서 테스트해 상세 오류 진단이 실제로 표시되는지 확인한다. 오류 메시지와 같은 파일의 CLI 직접 실행 결과를 대조해 근본 원인을 특정한다.


### MERGE-DIAGNOSTICS-001 — 진단 개선 main 반영 및 최종 CI 확인

- 날짜: 2026-11-30 (JST)
- PR #1은 squash merge 완료.
- main 반영 커밋: `0db8f60fa6bbc6b6bc8c00120889f9027aaf8cda`.
- 기존 Finder Services 구현, Info.plist NSServices, project.yml 연결은 그대로 유지됨.
- main push 후 Actions #107 / Run ID `46279773947`: **PASS**.
  - ARM64 Release build PASS.
  - MediaInfo CLI/dylib staging 및 verification PASS.
  - WAV smoke test PASS.
  - NSServices plist registration verification PASS.
  - app ad-hoc signature verification PASS.
  - Artifact upload PASS.
- 최종 main Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15317218709`
  - SHA-256: `2726f0e116afbc4acf367c4f67e9017038ae21bb2a6ab76ee260923691d76103`
  - Actions run: https://github.com/neulbo00/neulbo-media-info/actions/runs/46279773947
  - 만료 예정: 2026-12-13 15:42 UTC.
- 현재 판단: GitHub main의 진단 개선 코드와 ARM64 빌드/패키징은 검증 완료. 단, 실제 MOV/MP4/MXF 오류 파일의 Swift JSON 어댑터 처리 및 Finder end-to-end는 사용자 Mac에서 재시험해야 한다.
- 다음 재개 작업: 로컬 저장소를 백업/보존한 뒤 GitHub main 기준으로 전환하고, 이 Artifact 또는 동일 main 소스에서 앱을 실행해 실제 오류 진단을 확보한다. 로컬의 대체 AppDelegate는 Finder Services 구현을 덮어쓰므로 채택하지 않는다.
- 판정: **MERGED TO MAIN / MAIN CI PASS / USER-MAC MEDIA UI TEST PENDING**.


### MAC-APP7-LOCALE-UTF8-001 — GUI 유사 환경에서 MediaInfo 출력 인코딩 차이 확인

- 날짜: 2026-11-30 (JST)
- 대상 앱: `~/Downloads/neulbo MEDIA INFO 7.app`
- 대상 파일: 사용자가 Finder에서 오류를 보고한 일본어 파일명 MP4 원본.
- 동일 파일을 앱 번들 MediaInfo CLI로 두 환경에서 실행한 결과:
  - 일반 터미널 환경: exit 0, stdout 7,464 bytes, stderr 비어 있음, Python UTF-8 decode PASS, Swift Foundation UTF-8 decode PASS.
  - 깨끗한 GUI 유사 환경(`env -i`, `LANG=C`, `LC_ALL=C`): exit 0, stdout 7,464 bytes, stderr 비어 있음. 단, 일본어 파일명 문자가 `?`로 치환되고 Python UTF-8 decode FAIL (byte 170, invalid continuation byte), Swift Foundation UTF-8 decode FAIL.
  - 두 출력은 byte-for-byte 동일하지 않음. 파일 경로 및 CompleteName/FileName 계열 문자열에서 차이가 관찰됨.
- 해석:
  - MediaInfo 분석 자체와 exit status는 정상이며, locale 환경에 따라 일본어 경로 문자열의 출력 인코딩/치환 동작이 달라진다는 재현 증거를 확보했다.
  - 앱 7에서 보고된 UTF-8 디코딩 오류의 유력 원인은 Finder/GUI 실행 환경의 locale이 UTF-8이 아닌 상태로 MediaInfo CLI에 상속되는 것이다.
  - 단, Finder 프로세스의 실제 환경변수는 아직 직접 확인하지 않았으며, 앱 내부에서 명시적으로 UTF-8 locale을 지정한 재검증도 아직 하지 않았다. 따라서 원인은 강하게 특정됐으나 최종 확정 및 수정 완료로 판정하지 않는다.
- 다음 단계:
  1. 앱의 MediaInfo `Process`에 `LANG=en_US.UTF-8` 및 `LC_ALL=en_US.UTF-8`를 명시했을 때 UTF-8 출력이 유지되는지 사용자 Mac에서 확인한다.
  2. 확인되면 `MediaInfoCLIInspector.run`에서 자식 프로세스 환경을 명시적으로 UTF-8 locale로 설정한다.
  3. CI 빌드 후 앱 8에서 실제 일본어 파일명 원본을 Finder Services로 다시 검사한다.
  4. Finder Services 메뉴/콜드 런치/정보창 표시 경로는 별도 end-to-end PASS 전까지 미검증으로 유지한다.
- 판정: **LOCALE-DEPENDENT INVALID UTF-8 REPRODUCED / ROOT CAUSE HIGHLY LIKELY / APP FIX NOT YET APPLIED**.


### FIX-MEDIAINFO-UTF8-LOCALE-001 — MediaInfo 자식 프로세스 UTF-8 locale 고정

- 날짜: 2026-11-30 (JST)
- 근거: `MAC-APP7-LOCALE-UTF8-001`에서 동일한 번들 CLI/파일이 일반 터미널 및 UTF-8 locale에서는 UTF-8 디코딩 PASS, `LANG=C`/`LC_ALL=C`에서는 일본어 경로가 `?`로 치환되고 UTF-8 디코딩 FAIL함을 재현.
- 수정:
  - `MediaInfoCLIInspector.run`에서 MediaInfo 자식 프로세스 환경을 구성할 때 현재 프로세스 환경을 유지한다.
  - 자식 프로세스의 `LANG` 및 `LC_ALL`을 `en_US.UTF-8`로 명시한다.
  - Finder/GUI 앱의 locale이 UTF-8이 아니더라도 MediaInfo JSON 내 파일 경로/파일명이 UTF-8로 출력되도록 한다.
- 범위: MediaInfo 자식 프로세스 환경만 변경. Finder Services/AppDelegate/Info.plist 등록 및 UI 흐름은 변경하지 않는다.
- 검증 상태: 코드 수정 제안. macOS CI 빌드 및 실제 Finder Services 재검증 전이며, 수정 완료/PASS로 판정하지 않는다.
- 다음 단계: PR CI에서 ARM64 Release 빌드 및 기존 Services/패키징 검증을 수행하고, 새 앱에서 일본어 파일명 MP4 및 MOV/MXF 회귀 검사를 한다.
- 판정: **UTF-8 LOCALE FIX PROPOSED / RUNTIME VERIFICATION PENDING**.


### MERGE-MEDIAINFO-UTF8-LOCALE-001 — UTF-8 locale 수정 main 반영

- 날짜: 2026-11-30 (JST)
- PR [#2 Fix MediaInfo UTF-8 output under Finder locale](https://github.com/neulbo00/neulbo-media-info/pull/2) squash merge 완료.
- merge commit: `9f4a6dc62ae1dc0b20909258ee5b50d9e5446af9`.
- PR head: `dcd71d55d8276b8b8f616188570eda0f05f44276`.
- Actions #111 / Run ID `46281331475`: **PASS** (macOS ARM64 build 및 패키징 워크플로).
- 코드 확인: 기존 부모 프로세스 환경을 유지하고 MediaInfo 자식 프로세스에 `LANG=en_US.UTF-8`, `LC_ALL=en_US.UTF-8`를 지정한다.
- Finder Services/AppDelegate/Info.plist 등록 코드는 PR에서 변경하지 않았다.
- 검증 한계: CI 성공은 실제 Finder에서 일본어 파일명을 가진 MP4/MOV/MXF가 정보창에 표시되는 것을 증명하지 않는다. 사용자 Mac runtime 및 Finder end-to-end 검증은 계속 pending.
- 판정: **MERGED TO MAIN / PR CI PASS / USER-MAC RUNTIME AND FINDER END-TO-END PENDING**.


### SRC-REVIEW-002 — Finder 요청 중복 파일 선택 및 경로 fallback 검토

- 날짜: 2026-11-30 (JST)
- 기준 코드: UTF-8 locale merge 이후 GitHub main.
- `ContentView.addFiles(_:) `에서 새 URL을 목록에 추가한 뒤 `selectedURL`이 nil일 때만 `urls.first`를 선택하는 코드 확인.
- 영향: 앱이 이미 파일 A를 선택한 상태에서 Finder Services로 파일 B를 전달하면 B는 목록에 추가되지만 선택/정보창은 A에 남을 수 있다. Finder에서 새로 요청한 파일을 즉시 표시해야 한다는 제품 흐름과 불일치한다.
- 수정 방향: 유효한 incoming URL이 존재하면 첫 번째 incoming URL을 항상 선택한다. 기존 목록의 중복 여부와 관계없이 새 Finder 요청의 대상 파일을 선택해야 한다. 복수 파일 요청은 현재 UI 구조상 첫 번째 전달 파일을 선택하고 나머지는 라이브러리에 보존한다.
- `MediaInfoAppDelegate.analyzeService`의 마지막 문자열 fallback은 `URL(string: value)` 후 file URL만 허용한다. pasteboard가 raw filesystem path를 제공하는 경우 공백/비ASCII 경로를 올바르게 해석하지 못할 수 있다. 단, 우선 경로인 `NSFilenamesPboardType` 및 NSURL file URL 수신 경로는 별도로 존재하므로 fallback 입력 형식을 확인한 뒤 안전하게 보완한다.
- 판정: **SECOND-FILE SELECTION BUG CONFIRMED / RAW-STRING FALLBACK EDGE CASE IDENTIFIED**.
- 다음: 선택 버그를 독립 PR로 수정하고, raw path/file URL fallback은 구분 처리 및 테스트 후 반영한다.


### UTI-INVESTIGATION-001 — MXF/MTS/M2TS Finder Services 노출 조사 필요

- 날짜: 2026-11-30 (JST)
- 현재 `Info.plist`의 `NSSendFileTypes`는 `public.movie`, `public.video`, `public.audio`, `public.image`, `public.subtitle`이다.
- Finder 메뉴 노출은 파일 확장자 자체가 아니라 macOS가 해당 파일에 부여한 UTI와 선언된 타입의 상속 관계에 영향을 받는다.
- Antigravity의 MXF/MTS/M2TS 노출 우려는 타당한 검증 항목이나, 현재 실제 사용자 Mac의 파일 UTI 결과가 없으므로 메뉴가 누락된다고 확정하지 않는다.
- 다음: 사용자 Mac에서 대표 MXF/MTS/M2TS 파일에 대해 `mdls -name kMDItemContentType -name kMDItemContentTypeTree`를 실행하고, 필요 시 Swift `UTType` conformance 확인. 실측 전 `UTImportedTypeDeclarations`를 추측으로 추가하지 않는다.
- 판정: **UTI MAPPING NOT VERIFIED / NO PLIST CHANGE YET**.

### PR-TRACKING-001 — Finder 전달/선택 후속 수정 진행 상태

- 날짜: 2026-11-30 (JST)
- PR #3 [Select the latest file received from Finder Services](https://github.com/neulbo00/neulbo-media-info/pull/3)
  - 브랜치: `fix/finder-select-latest-requested-file`
  - head: `2feca12514b5dab7bba4f25bfc661b8fb291ef53`
  - 수정: 새 Finder 요청의 첫 번째 유효 file URL을 항상 선택해 상세창이 새 요청 파일로 전환되도록 함.
  - Actions #114 / Run ID `46282135136`: 기록 시점 **IN PROGRESS**.
  - 사용자 Mac A→B 전환/복수 파일/동일 파일 재요청 검증: pending.
- PR #4 [Handle raw file paths in Finder Services fallback](https://github.com/neulbo00/neulbo-media-info/pull/4)
  - 브랜치: `fix/finder-file-path-fallback`
  - head: `c1680a6167f8d35e607b847c325dceab776df4f3`
  - 수정: raw absolute POSIX path는 `URL(fileURLWithPath:)`, serialized file URL은 `URL(string:)`로 구분 처리.
  - Actions workflow: PR 생성 직후 아직 run 확인 전.
  - 사용자 Mac pasteboard 실측: pending.
- 두 PR 모두 main에 아직 병합하지 않았다. CI 결과 확인 후 각각 검토한다.


### UTI-INVESTIGATION-002 — Apple 시스템 UTI 문서 대조

- 날짜: 2026-11-30 (JST)
- Apple 공식 문서 [System-declared uniform type identifiers](https://developer.apple.com/documentation/uniformtypeidentifiers/system-declared-uniform-type-identifiers)에는 `UTType.mpeg2TransportStream`이 MPEG-2 transport stream movie format을 나타내는 시스템 타입으로 등재되어 있다.
- Apple 공식 문서 [UTType.video](https://developer.apple.com/documentation/uniformtypeidentifiers/uttype-swift.struct/video)는 `public.video`가 `UTType.movie`에 conform한다고 명시한다.
- 다만 확인한 문서 내용만으로 `public.mpeg-2-transport-stream`이 `public.movie`에 conform하는지, 사용자 Mac의 .mts/.m2ts 확장자가 실제로 그 타입으로 해석되는지까지 확정할 수 없다.
- 확인한 Apple 시스템 타입 목록에는 MXF 전용 시스템 UTI가 명시적으로 확인되지 않았다. 서드파티 앱이 등록한 UTI일 가능성은 있으나 사용자 Mac의 실제 등록 상태는 미확인.
- 결론: 공식 문서만으로 NSSendFileTypes를 추가/수정하지 않는다. 사용자 Mac에서 .mxf, .mts, .m2ts 각각의 `kMDItemContentType` 및 `kMDItemContentTypeTree`를 실측한 후 필요한 UTI 선언을 결정한다.
- 판정: **APPLE MPEG-2 TS TYPE CONFIRMED / MOVIE CONFORMANCE AND LOCAL EXTENSION MAPPING UNVERIFIED / MXF UTI UNVERIFIED**.
### PR-TRACKING-002 — Finder 후속 PR 최신 상태 정정

- 날짜: 2026-11-30 (JST)
- PR #3과 PR #4는 main의 최신 WORK_LOG 기록과 병합 충돌이 발생해 병합하지 않고 닫았다. 코드 변경을 폐기한 것은 아니다.- 동일 수정은 최신 main을 기준으로 새 PR로 재작성했다:
  - PR #5 [Select the latest file received from Finder Services](https://github.com/neulbo00/neulbo-media-info/pull/5), branch `fix/finder-select-latest-requested-file-v2`, head `9a635eef6da09021337af914482d7c0691907dc1`.
  - PR #6 [Handle raw file paths in Finder Services fallback](https://github.com/neulbo00/neulbo-media-info/pull/6), branch `fix/finder-file-path-fallback-v2`, head `f067860216d532002628af97ecc9dbf8f45e8b14`.
- PR #5 Actions #117 / Run ID `46282327201`: 기록 시점 **IN PROGRESS**.
- PR #6 Actions: 기록 시점 아직 run 확인 전.
- 두 PR은 최신 main에서 시작해 작업 일지 충돌을 피하도록 재작성했다. CI 통과 후 병합한다.
### PR-TRACKING-003 — 최신 코드 전용 PR 상태

- 날짜: 2026-11-30 (JST)
- 이전 PR #3/#4/#5/#6은 작업 일지 변경 충돌을 피하기 위한 재작성 과정에서 모두 닫았으며, 병합되지 않았다.
- 현재 활성 PR은 모두 최신 main 기반이며 코드 파일만 변경한다. 작업 일지는 main에서 통합 기록한다.
  - PR #7: [Select the latest file received from Finder Services](https://github.com/neulbo00/neulbo-media-info/pull/7), head `cef04bf1b83a6d24ba7577371e799b56b27d5e15`, Actions #120 / Run ID `46282442328`.
  - PR #8: [Handle raw file paths in Finder Services fallback](https://github.com/neulbo00/neulbo-media-info/pull/8), head `7878b2fca475ffea58e746ec238166532a0bf1d3`, Actions #121 / Run ID `46282446181`.
  - PR #9: [Remove text-only context filter from Finder file service](https://github.com/neulbo00/neulbo-media-info/pull/9), head `9205fcde3da053a461ba86a6f755ae309860fe3a`, Actions #122 / Run ID `46282451510`.
- 기록 시점 세 PR의 macOS Build workflow는 모두 **IN PROGRESS**.
- PR #9은 Apple Services Properties 문서 근거에 따라 `NSRequiredContext`를 빈 딕셔너리로 바꾸며, `NSSendFileTypes`와 Finder service provider 코드는 보존한다.
- 병합 후 각 PR의 CI 결과와 실제 Finder GUI 검증 대기 항목을 이 문서에 반영한다.
### MERGE-FINDER-SECOND-FILE-001 — 새 Finder 요청 파일 자동 선택 수정

- 날짜: 2026-11-30 (JST)
- PR #7 [Select the latest file received from Finder Services](https://github.com/neulbo00/neulbo-media-info/pull/7) squash merge 완료.
- main merge commit: `45e84da3ba5a0045c14c0eb09bbcff32f03281f7`.
- Actions #120 / Run ID `46282442328`: **PASS**. ARM64 빌드, MediaInfo 런타임 스테이징/검증, WAV smoke test, Services plist 검사, 앱 서명 검증 및 Artifact 업로드 완료.
- `ContentView.addFiles(_:)`는 유효한 incoming file URL 중 첫 항목을 매번 선택한다. 기존 목록 중복은 방지하면서 동일 파일 재요청에도 해당 파일로 상세 화면을 전환한다.
- Finder Services/AppDelegate/Info.plist 등록은 변경하지 않았다.
- 사용자 Mac에서 A를 표시 중 B를 Finder Services로 요청하는 GUI 회귀 테스트는 pending.
- 판정: **MERGED TO MAIN / CI PASS / MAC GUI REGRESSION PENDING**.


### FINDER-SERVICES-CONTEXT-001 — NSRequiredContext 텍스트 필터 문제 확인 및 수정 제안

- 날짜: 2026-11-30 (JST)
- 현재 main의 Info.plist는 `NSRequiredContext` 안에 `NSTextContent = FilePath`를 지정하고 있었다.
- Apple Services Properties 문서: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/SysServices/Articles/properties.html
- Apple 문서는 `NSRequiredContext`가 서비스 메뉴 표시 조건을 제한하며, 필터링이 필요 없을 때 빈 딕셔너리를 지정해야 한다고 명시한다. 이 항목을 생략하면 서비스가 등록되더라도 Services 메뉴에 자동 표시되지 않을 수 있다.
- 같은 문서는 `NSTextContent = FilePath`가 선택된 텍스트에 FilePath 유형이 포함될 때만 서비스가 제공된다고 설명한다. 이는 Finder에서 파일 항목 자체를 선택하는 조건과 다르다.
- 따라서 파일 기반 Finder 서비스에 이 텍스트 선택 조건을 둔 것은 부적절할 가능성이 높다. 이를 빈 딕셔너리로 바꾸는 PR #9를 준비했다. `NSSendFileTypes`, 서비스 메뉴명, selector, port name 및 AppDelegate는 보존한다.
- PR #9: https://github.com/neulbo00/neulbo-media-info/pull/9. CI 및 실제 Finder Services 메뉴 노출 검증 pending.
- 판정: **APPLE DOCUMENTATION-BASED CONTEXT FILTER ISSUE IDENTIFIED / FIX PR OPEN / FINDER GUI VERIFICATION PENDING**.
### MERGE-FINDER-RAW-PATH-001 — Finder raw path fallback 수정 main 반영

- 날짜: 2026-11-30 (JST)
- PR #8 [Handle raw file paths in Finder Services fallback](https://github.com/neulbo00/neulbo-media-info/pull/8) squash merge 완료.
- main merge commit: `2086b90b18fa1c0fd6c4ec9e1a13b6af16771d04`.
- Actions #121 / Run ID `46282446181`: **PASS**. ARM64 빌드, MediaInfo 런타임 스테이징/검증, WAV smoke test, Services plist 검사, 앱 서명 검증 및 Artifact 업로드 완료.
- AppDelegate의 최종 문자열 fallback에서 absolute POSIX path와 serialized file URL을 구분한다. raw path는 `URL(fileURLWithPath:)`로 생성해 공백/비ASCII 경로를 안전하게 처리한다. 기존 NSFilenamesPboardType 및 NSURL file URL 우선 경로는 유지.
- 사용자 Mac에서 실제 Finder pasteboard fallback 경로를 강제로 재현하는 검증은 pending.
- 판정: **MERGED TO MAIN / CI PASS / MAC PASTEBOARD RUNTIME TEST PENDING**.


### MERGE-FINDER-SERVICES-CONTEXT-001 — Finder Services 텍스트 필터 제거

- 날짜: 2026-11-30 (JST)
- PR #9 [Remove text-only context filter from Finder file service](https://github.com/neulbo00/neulbo-media-info/pull/9) squash merge 완료.
- main merge commit: `015c0f9088a880443cd7e3d8b8c278e6ce0311dd`.
- Actions #122 / Run ID `46282451510`: **PASS**. ARM64 빌드, MediaInfo 런타임 스테이징/검증, WAV smoke test, Services plist 검사, 앱 서명 검증 및 Artifact 업로드 완료.
- `Info.plist`의 `NSRequiredContext`를 빈 딕셔너리로 변경했다. `NSTextContent=FilePath` 텍스트 선택 필터를 제거했다.
- 보존: `NSSendFileTypes`의 public.movie/public.video/public.audio/public.image/public.subtitle, 메뉴명 `미디어 정보 보기`, `NSMessage=analyzeService`, `NSPortName=neulbo MEDIA INFO`, AppDelegate service provider 구현은 변경하지 않았다.
- 판정: **MERGED TO MAIN / CI PASS / FINDER MENU VISIBILITY AND COLD-LAUNCH GUI TEST PENDING**.


### MAIN-INTEGRATION-STATUS-001 — Finder 통합 후속 수정 3건 main 반영

- 날짜: 2026-11-30 (JST)
- UTF-8 locale fix PR #2, Finder 새 요청 파일 선택 PR #7, raw path fallback PR #8, Services context filter PR #9가 모두 main에 반영됐다.
- PR #7/#8/#9 각각의 macOS ARM64 build/package CI가 PASS했다.
- 위 CI는 앱 빌드, MediaInfo runtime staging/verification, 합성 WAV smoke test, Info.plist Services registration 검사, ad-hoc signature 검증 및 Artifact 업로드를 확인한다.
- 이 CI 결과만으로 실제 Finder 메뉴 노출, cold launch, 일본어 파일명 MP4 분석, A→B 재요청, raw path fallback 및 MXF/MTS/M2TS 메뉴 노출을 PASS로 판정하지 않는다.
- 남은 핵심 검증은 사용자 Mac에서 최신 main Artifact를 실행해 Finder 메뉴 노출 → 앱 cold launch → 선택 파일 정보창 표시 → 앱 실행 중 새 파일 전환을 end-to-end로 확인하는 것이다.
- 판정: **MAIN CODE AND CI INTEGRATION PASS / USER MAC FINDER END-TO-END PENDING**.
### STATUS-CORRECTION-001 — 최신 main 반영 상태 최종 정정

- 날짜: 2026-11-30 (JST)
- 본 항목은 위의 PR-TRACKING-002/003 및 FINDER-SERVICES-CONTEXT-001에 기록된 당시의 'pending/open' 상태를 최신 상태로 정정한다.
- PR #2 UTF-8 locale fix: merged to main (`9f4a6dc62ae1dc0b20909258ee5b50d9e5446af9`), Actions #111 PASS.
- PR #7 Finder 새 요청 파일 선택: merged to main (`45e84da3ba5a0045c14c0eb09bbcff32f03281f7`), Actions #120 PASS.
- PR #8 raw path fallback: merged to main (`2086b90b18fa1c0fd6c4ec9e1a13b6af16771d04`), Actions #121 PASS.
- PR #9 NSRequiredContext text filter removal: merged to main (`015c0f9088a880443cd7e3d8b8c278e6ce0311dd`), Actions #122 PASS.
- PR #3/#4/#5/#6은 재작성/충돌 정리 과정에서 닫혔으며 merge되지 않았다. 최종 유효 변경은 PR #7/#8/#9이다.
- 최신 main 코드 확인: `ContentView.addFiles`가 새 요청 파일을 항상 선택하고, `MediaInfoAppDelegate`가 raw absolute path를 안전하게 file URL로 변환하며, `Info.plist`의 `NSRequiredContext`는 빈 딕셔너리다.
- 실제 Finder 메뉴 노출, cold launch, 일본어 파일명 파일 정보창 표시, 두 번째 파일 전환, MXF/MTS/M2TS 확장자별 메뉴 노출은 사용자 Mac end-to-end 검증 전까지 pending.
- 판정: **LATEST MAIN CODE MERGED / PR CI PASS / USER MAC END-TO-END PENDING**.

### MAC-XCODE-RELEASE-BUILD-001 — 최신 main 로컬 Release ARM64 빌드

- 날짜: 2026-11-30 (JST)
- 사용자 Mac 환경: Apple Silicon MacBook Air, Xcode 27.2, XcodeGen 2.49.0.
- 로컬 저장소: `$HOME/Developer/neulbo-media-info`.
- 기준 브랜치: `sync/github-main-20261130-011559`, HEAD `fc65cb7` (당시 `origin/main`과 동일).
- XcodeGen으로 `neulbo-media-info.xcodeproj` 생성 및 `NeulboMediaInfo` scheme 확인 완료. 생성된 `.xcodeproj`는 의도대로 untracked 상태이며 커밋 대상이 아니다.
- 실행 구성: Release / arm64 / generic macOS destination / DerivedData `build/DerivedData`.
- 결과: **BUILD SUCCEEDED / BUILD PASS**. `neulbo MEDIA INFO.app`이 `build/DerivedData/Build/Products/Release/` 아래 생성된 것을 `ls -ld`로 확인.
- Xcode 로그의 CodeSign 단계는 `Sign to Run Locally` identity를 사용해 로컬 ad-hoc 서명을 수행했다.
- 컴파일 경고 2건:
  - `AVFoundationInspector.swift:62`: `CMFormatDescription`에서 `CMVideoFormatDescription`으로의 조건부 캐스팅이 항상 성공한다는 경고.
  - `AVFoundationInspector.swift:93`: `CMFormatDescription`에서 `CMAudioFormatDescription`으로의 조건부 캐스팅이 항상 성공한다는 경고.
  - 두 항목 모두 warning이며 빌드는 성공했다. 기능 오류나 빌드 실패로 판정하지 않는다. 후속 코드 정리 후보로 남긴다.
- Xcode 로그에 `Supported platforms ... is empty` 및 App Intents metadata extraction skipped 경고도 출력됐으나, 현재 빌드 결과는 성공이며 앱 번들이 생성됐다. 해당 경고의 런타임 영향은 별도 문제가 관찰되기 전까지 단정하지 않는다.
- 이 결과가 증명하는 것: 최신 main 소스가 사용자 Mac의 Xcode 27.2에서 Release arm64로 컴파일·링크되고 앱 번들이 생성됨.
- 이 결과가 증명하지 않는 것: MediaInfo CLI/dylib가 앱에 스테이징되었다는 것, 번들 CLI 실행/JSON 분석, 최종 앱 서명 검증, Finder Services 메뉴 노출, cold launch, 실제 파일 정보 표시.
- 다음 순서(저장소 스크립트 기준):
  1. `bash Scripts/stage-mediainfo.sh "build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app"`
  2. `bash Scripts/verify-bundled-mediainfo.sh "build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app"`
  3. `bash Scripts/test-bundled-mediainfo.sh "build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app"`
  4. `THIRD_PARTY_NOTICES.md`를 앱 Resources에 복사한 뒤 `bash Scripts/sign-and-verify-app.sh "build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app"` 실행.
  5. 완성된 앱에서 Finder Services GUI end-to-end 검증.
- 후속 결과 정정: MAC-LOCAL-BUNDLE-VERIFY-001에서 MediaInfo 런타임 스테이징/검증, 합성 WAV smoke test, Third-party Notices 복사 및 최종 앱 ad-hoc 서명 검증까지 사용자 Mac에서 PASS했다. Finder GUI end-to-end 검증은 여전히 pending이다.
- 판정: **LOCAL RELEASE ARM64 BUILD PASS / BUNDLED MEDIAINFO AND FINDER E2E NOT TESTED**.


### MAC-LOCAL-BUNDLE-VERIFY-001 — 사용자 Mac 앱 번들 런타임 분석 및 최종 서명 검증

- 날짜: 2026-11-30 (JST)
- 기준 저장소: `$HOME/Developer/neulbo-media-info`.
- 기준 브랜치: `sync/github-main-20261130-011559`, 사용자 보고 기준 `origin/main`과 동기화된 상태.
- 앱 경로: `build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app`.
- MediaInfo 번들 스테이징은 앞선 사용자 실행에서 PASS:
  - MediaInfo CLI v26.10 및 `libmediainfo.0.dylib`, `libzen.0.dylib`를 앱에 배치.
  - 세 바이너리의 arm64 아키텍처, 서명, 번들 내부 의존성 및 버전 검증을 통과.
  - `MediaInfo bundle verification passed.`
- 이번 사용자 실행 결과:
  - `Scripts/test-bundled-mediainfo.sh`: **PASS**.
  - 합성 WAV의 General 및 Audio 트랙, 48 kHz, stereo 2채널, 16-bit 메타데이터 assertion 통과.
  - 출력: `Synthetic WAV metadata assertions passed.`, `Bundled MediaInfo media-analysis smoke test passed.`
  - `THIRD_PARTY_NOTICES.md`를 앱의 `Contents/Resources/THIRD_PARTY_NOTICES.md`로 복사 완료. 이후 명령이 중단 없이 진행된 것으로 확인.
  - `Scripts/sign-and-verify-app.sh`: **PASS**. 앱 번들에 ad-hoc 서명을 다시 적용하고 `codesign --verify --deep --strict` 검증 성공.
  - 최종 앱 실행 파일은 Mach-O thin arm64, bundle identifier `com.neulbo.media-info`, 서명 유형 `adhoc`, TeamIdentifier 없음.
  - 마지막 독립 `codesign --verify --deep --strict --verbose=2`도 `valid on disk` 및 `satisfies its Designated Requirement`로 종료.
- 로컬 Git 상태: `sync/github-main-20261130-011559...origin/main`; 추적 파일 변경 없음. `neulbo-media-info.xcodeproj/`만 untracked로 확인됨. XcodeGen 생성 산출물이므로 커밋하지 않는다.
- 이 결과가 증명하는 것: 사용자 Mac에서 생성한 Release 앱 번들에 MediaInfo 런타임이 포함되고, 번들 CLI의 합성 WAV 분석 및 앱 전체 ad-hoc 서명 검증이 성공했다.
- 이 결과가 증명하지 않는 것: 일본어 파일명 MP4/MOV/MXF 실파일 분석, Finder Services 메뉴 노출, 앱 cold launch, Finder 파일 전달 및 정보창 표시, 앱 실행 중 A→B 파일 전환, MTS/M2TS/MXF별 메뉴 노출. 해당 항목은 실제 Finder GUI 테스트 전까지 pending.
- 서명 범위: 현재 서명은 로컬 개발·검증용 ad-hoc 서명이다. Developer ID 서명, Hardened Runtime 배포 설정 및 Apple notarization은 완료되지 않았다.
- 다음 단계: 이 완성된 앱을 구분 가능한 임시 위치에 설치/복사한 뒤 앱을 완전히 종료하고 Finder에서 테스트 파일 우클릭 → `미디어 정보 보기`를 실행한다. 메뉴 노출, cold launch, 선택 파일의 정보 표시, 앱 실행 중 다른 파일을 다시 요청했을 때 상세 화면이 새 파일로 전환되는지 순서대로 검증한다.
- 판정: **LOCAL RELEASE APP / BUNDLED MEDIAINFO WAV SMOKE TEST / AD-HOC APP SIGNATURE PASS / FINDER GUI END-TO-END PENDING**.


### MAC-LOCAL-MEDIA-FILES-001 — 실제 미디어 파일 정보 표시 확인

- 날짜: 2026-11-30 (JST)
- 대상 앱: `build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app` (최신 로컬 Release 앱).
- 사용자가 테스트 미디어 파일들을 실행/열어 정보 표시를 확인했고, 파일들의 정보가 문제없이 표시되었다고 보고함.
- 결과: **PASS (사용자 보고)**.
- 범위: 실제 미디어 파일에서 앱의 분석 결과와 정보 표시가 정상 동작한 것으로 기록한다. 다만 이번 보고에는 구체적인 파일명·컨테이너/코덱·파일 수가 포함되지 않아 포맷별 테스트 매트릭스는 확정하지 않는다.
- Finder에서 앱을 종료한 상태로 우클릭 메뉴를 선택해 cold launch한 것인지, 앱 실행 중 파일을 연 것인지가 명시되지 않았다. 따라서 Finder Services 메뉴 노출, cold launch, Finder 파일 전달 및 A→B 재요청은 별도 GUI E2E 확인 전까지 pending으로 유지한다.
- 기존 합성 WAV smoke test PASS 및 최종 앱 ad-hoc signature PASS는 MAC-LOCAL-BUNDLE-VERIFY-001에 기록되어 있다.
- 판정: **LOCAL APP REAL-MEDIA DISPLAY PASS (USER-REPORTED) / FINDER SERVICES END-TO-END PENDING**.


### MAC-FINDER-STALE-APP-DISPATCH-001 — Finder Services가 구형 앱 7을 실행하는 현상 확인

- 날짜: 2026-11-30 (JST)
- 사용자 재현 보고: 최신 Release 앱을 종료한 상태에서 Finder의 파일 우클릭 → `미디어 정보 보기`를 선택했을 때 `~/Downloads/neulbo MEDIA INFO 7.app`이 실행됨.
- 확인된 앱 경로:
  - 최신 로컬 Release: `~/Developer/neulbo-media-info/build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app`
  - 구형 앱 7: `~/Downloads/neulbo MEDIA INFO 7.app`
- 두 앱 모두 `CFBundleIdentifier = com.neulbo.media-info`.
- 두 앱 모두 Finder Services에 `NSMessage=analyzeService`, `NSPortName=neulbo MEDIA INFO`, 메뉴명 `미디어 정보 보기`를 등록.
- 최신 앱의 `NSRequiredContext`는 빈 딕셔너리이며, 구형 앱 7에는 이전 설정인 `NSTextContent=FilePath`가 남아 있음.
- 실행 파일 SHA-256:
  - 최신 Release 앱: `cf92b411042ae76f63045ac1a600dae11962de498f5e4e16f745103abb0a1b5a`
  - 구형 앱 7: `3d598fcbf939701efccf6695c33fc04c17b431391c695fe317ba8a14cbf223ee`
  - 서로 다른 실행 파일임을 확인.
- `CFBundleVersion`은 두 앱의 Info.plist에서 키를 찾지 못해 버전 비교는 수행되지 않음.
- `lsregister -dump`에서 동일 identifier가 여러 레코드로 출력됐으나, 사용한 grep/context 필터가 실제 앱 경로를 보존하지 못했고 일부 인접 레코드의 다른 bundle id까지 섞였음. 따라서 Launch Services가 선택한 등록 경로는 아직 특정하지 않음.
- 현재 실행 프로세스 조회(`pgrep -alf`) 시점에는 MediaInfo 프로세스가 없었음.
- 해석: 구형 앱과 최신 앱이 동일한 bundle identifier 및 Services port/message를 공유하고, Finder 호출 시 구형 앱이 실제 실행되는 현상까지 확인됨. Launch Services의 중복 등록/서비스 제공자 선택 충돌이 유력한 조사 방향이나, 등록 데이터만으로 직접 원인을 확정하지 않음.
- 다음: Spotlight 메타데이터 검색으로 동일 bundle identifier 앱 경로를 간결하게 열거하고, 필요하면 Launch Services dump에서 해당 레코드의 실제 path를 분리 추출한다. 경로 확인 전 앱 삭제, Launch Services 전체 초기화, 서비스 재등록은 수행하지 않는다.
- 판정: **FINDER SERVICE DISPATCH TO OLD APP 7 CONFIRMED / DUPLICATE BUNDLE ID AND SERVICE REGISTRATION CONFIRMED / LAUNCH SERVICES ROOT CAUSE PENDING**.


### MAC-FINDER-DUPLICATE-REGISTRY-002 — 동일 Bundle ID 앱 10개 검색 확인

- 날짜: 2026-11-30 (JST)
- 사용자 Mac에서 실행한 `mdfind "kMDItemCFBundleIdentifier == 'com.neulbo.media-info'"` 결과, 동일 Bundle ID 앱 경로 10개 확인:
  - `~/Downloads/neulbo MEDIA INFO.app`
  - `~/Downloads/neulbo MEDIA INFO 2.app`
  - `~/Downloads/neulbo MEDIA INFO 3.app`
  - `~/Downloads/neulbo MEDIA INFO 4.app`
  - `~/Downloads/neulbo MEDIA INFO 5.app`
  - `~/Downloads/neulbo MEDIA INFO 6.app`
  - `~/Downloads/neulbo MEDIA INFO 7.app`
  - `~/Developer/neulbo-media-info/build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app`
  - `~/Developer/neulbo-media-info/build/github-main-20261130-004915/Build/Products/Release/neulbo MEDIA INFO.app`
  - `~/Applications/neulbo MEDIA INFO - Finder Test.app`
- 이 검색은 Spotlight 메타데이터의 Bundle ID 일치 결과이며, 모든 앱이 현재 Launch Services의 활성 서비스 제공자로 등록됐거나 선택된다는 뜻은 아니다.
- 기존 확인 사항: 최신 로컬 Release와 Downloads의 앱 7은 같은 Bundle ID 및 Finder service port/message를 가지며, 실행 파일 SHA-256은 각각 `cf92b411...` 및 `3d598fcb...`로 다르다. Finder 메뉴 선택 시 앱 7이 실행되는 현상은 사용자 재현으로 확인.
- 이전 `lsregister -dump | grep -B/-A ...` 출력은 경로를 보존하지 못했으므로 서비스 제공자 경로를 식별하는 근거로 사용하지 않는다.
- 다음: 검색된 10개 앱의 경로별 실행 파일 SHA-256과 Finder Services port/menu 설정을 간결하게 비교한다. 결과 확인 전 어떤 앱도 삭제·이동하지 않고 Launch Services 전체 초기화도 수행하지 않는다.
- 판정: **10 MATCHING BUNDLE-ID APP PATHS FOUND / ACTUAL SERVICE PROVIDER PATH NOT YET IDENTIFIED**.


### MAC-FINDER-SERVICE-APP-HASH-MATRIX-001 — 동일 Bundle ID 앱 10개 실행 파일 및 Services 설정 비교

- 날짜: 2026-11-30 (JST)
- 사용자 Mac에서 실행한 mdfind 검색 결과 10개 경로를 대상으로 실행 파일 SHA-256 앞 12자리와 NSServices 첫 항목의 NSPortName을 수집.
- 결과:
  - ~/Downloads/neulbo MEDIA INFO.app, 2.app, 3.app: 실행 파일 해시 prefix 37460d660b5f, 첫 Services port 조회 결과 NONE.
  - ~/Downloads/neulbo MEDIA INFO 4.app: d04e3fb4e048, 첫 Services port 조회 결과 NONE.
  - ~/Downloads/neulbo MEDIA INFO 5.app 및 6.app: 1b1349ca89a0, 첫 Services port neulbo MEDIA INFO.
  - ~/Downloads/neulbo MEDIA INFO 7.app: 3d598fcbf939, 첫 Services port neulbo MEDIA INFO.
  - 현재 로컬 Release ~/Developer/neulbo-media-info/build/DerivedData/Build/Products/Release/neulbo MEDIA INFO.app: cf92b411042a, 첫 Services port neulbo MEDIA INFO.
  - 별도 빌드 ~/Developer/neulbo-media-info/build/github-main-20261130-004915/Build/Products/Release/neulbo MEDIA INFO.app: 843e3fd71f0e, 첫 Services port neulbo MEDIA INFO.
  - ~/Applications/neulbo MEDIA INFO - Finder Test.app: cf92b411042a, 첫 Services port neulbo MEDIA INFO.
- 해시 prefix가 같은 앱 복사본:
  - Downloads 5와 6은 실행 파일 SHA-256 prefix가 동일.
  - 현재 Release와 Finder Test 앱은 실행 파일 SHA-256 prefix가 동일.
  - Downloads 기본/2/3도 실행 파일 SHA-256 prefix가 동일.
- 서비스 등록 비교:
  - 이 검사에서 NSServices:0:NSPortName 조회가 성공한 앱은 Downloads 5/6/7, 현재 Release, 별도 빌드, Finder Test 총 6개.
  - 나머지 4개는 첫 번째 NSServices 항목에서 해당 키를 읽지 못했다. 이는 전체 앱에 서비스가 전혀 없다는 최종 판정이 아니라, 해당 plist 경로의 첫 항목에서 값을 찾지 못했다는 범위로 한정한다.
  - 조회 성공한 모든 port는 동일한 neulbo MEDIA INFO 값.
- 앞서 확인된 전체 실행 파일 SHA-256과 연결:
  - 현재 Release cf92b411042a...는 이전 기록의 cf92b411042ae76f63045ac1a600dae11962de498f5e4e16f745103abb0a1b5a와 prefix가 일치.
  - Downloads 7 3d598fcbf939...는 이전 기록의 3d598fcbf939701efccf6695c33fc04c17b431391c695fe317ba8a14cbf223ee와 prefix가 일치.
- 해석: 동일 Bundle ID 앱들 사이에 여러 세대의 실행 파일과 동일 바이너리 복사본이 혼재하며, 최소 6개 앱에서 같은 Finder Services port가 설정된 사실을 확인. 이 검사만으로 Finder가 실제로 어떤 앱 경로를 서비스 제공자로 선택하는지는 특정할 수 없다. 앱 7이 Finder 선택 시 실행됐다는 사용자 재현은 별도 근거로 유지한다.
- 조치 제한: 원인 식별 전 앱 삭제/이동, Launch Services 데이터베이스 전체 초기화, 임의 서비스 재등록은 하지 않는다.
- 다음: Launch Services 등록 레코드에서 com.neulbo.media-info의 서비스 항목과 실제 bundle URL/path를 연결해 확인한다. 경로 매핑이 불가능하면 Finder 서비스 실행 직후 실행 프로세스의 executable path를 직접 수집해 범위를 좁힌다.
- 판정: **10 APP PATHS HASHED / 6 FIRST-SERVICE PORT MATCHES / DUPLICATE EXECUTABLE COPIES IDENTIFIED / ACTUAL LAUNCH SERVICES PROVIDER PATH PENDING**.


### MAC-FINDER-PROCESS-SNAPSHOT-001 — Finder 서비스 실행 직후 프로세스 검색 결과 없음

- 날짜: 2026-11-30 (JST)
- Finder 서비스 실행 후 사용자가 `pgrep -alf "neulbo MEDIA INFO"` 및 해당 PID에 대한 `lsof -d txt` 조회를 실행.
- 결과: `RUNNING MEDIAINFO PROCESSES`와 `EXECUTABLE PATHS` 모두 출력 항목이 없었음.
- 해석: 해당 명령 실행 시점에 지정 문자열과 일치하는 프로세스가 검색되지 않았다. 이 결과만으로 앱이 실행되지 않았는지, 프로세스 이름/검색 문자열이 다른지, 앱이 이미 종료됐는지는 구분할 수 없다. Finder가 선택한 앱 경로는 여전히 미확인.
- 앞서 사용자가 Finder 메뉴 선택 시 Downloads의 `neulbo MEDIA INFO 7.app`이 실행됐다고 보고한 사실은 유지한다. 이번 프로세스 스냅샷은 그 과거 재현을 반증하지 않는다.
- 다음: Finder에서 서비스를 다시 실행하고 정보창이 표시된 상태에서 `ps -axo pid=,ppid=,comm=,args=` 전체 목록을 앱 이름의 대소문자 비구분 검색으로 확인한다. 검색된 PID가 있으면 `lsof -a -p PID -d txt`로 실제 실행 파일 경로를 확인한다.
- 판정: **NO MATCHING PROCESS IN THIS SNAPSHOT / SERVICE PROVIDER PATH STILL UNKNOWN**.


### MAC-FINDER-INFO-WINDOW-VISIBILITY-001 — Finder 서비스 실행 후 정보창 표시 확인

- 날짜: 2026-11-30 (JST)
- 사용자가 Finder 파일 우클릭 → `미디어 정보 보기`를 실행했을 때 최종적으로 미디어 정보창이 표시된다고 확인.
- 사용성 문제: 서비스 실행 직후 앱/정보창이 전면에 나타나지 않아 사용자가 별도로 프로그램을 찾아 확인해야 했음.
- 이번 확인으로 Finder 서비스 요청, 앱 실행, 파일 분석 후 정보창 표시까지의 동작은 사용자 보고 기준으로 확인됐다.
- 아직 미확인:
  - 정보창이 표시되기까지의 지연 및 창이 뒤에 표시되는 정확한 상태.
  - Finder 서비스가 호출한 앱의 실제 경로/버전. Downloads 7 실행 재현은 기존 기록에 유지하되, 이번 확인만으로 현재 서비스 제공자를 특정하지 않는다.
  - 앱 활성화 및 창 전면 표시 코드의 원인.
- 직전 프로세스 검색 스냅샷에서 일치 프로세스가 없었던 결과는 검색 시점/조건에 한정하며, 이번 정보창 표시 보고와 모순으로 처리하지 않는다.
- 다음: 앱 활성화 및 창 표시 구현을 소스에서 검토하고, 서비스 요청 시 앱 활성화와 정보창 전면 표시가 보장되는지 확인한다. 서비스 제공자 경로 식별은 별도 진단으로 계속한다.
- 판정: **FINDER SERVICE RESULT WINDOW DISPLAY CONFIRMED (USER-REPORTED) / FOREGROUND ACTIVATION ISSUE OPEN / SERVICE PROVIDER PATH UNKNOWN**.


### MAC-PROJECT-MIDPOINT-AUDIT-001 — Finder 동작 중간 점검 및 전면 표시 코드 검토

- 날짜: 2026-11-30 (JST)
- 사용자 최종 확인: Finder 파일 우클릭 → `미디어 정보 보기` 실행 후 **미디어 정보창 자체는 최종적으로 표시됨**. 따라서 서비스 요청 수신, 앱 실행, 파일 분석 및 정보 화면 렌더링의 기본 경로는 사용자 보고 기준으로 동작한다.
- 사용자 경험 문제: 앱/정보창이 처음부터 전면에 나타나지 않아 사용자가 Dock 또는 다른 방식으로 프로그램을 찾아야 하는 상황이 발생.
- 현재 main 소스 검토:
  - `MediaInfoAppDelegate.analyzeService`는 파일 URL을 수신한 뒤 `appState.open(urls)`, `NSApp.activate(ignoringOtherApps: true)`, `NSApp.unhide(nil)`, 기존 `NSApp.windows` 중 key 가능 창의 `makeKeyAndOrderFront(nil)`를 순서대로 즉시 실행한다.
  - `MediaInfoAppState.open`은 `@Published incomingURLs`를 변경한다.
  - `ContentView`는 SwiftUI `onChange(of: appState.incomingURLs)`에서 파일을 추가/선택하고, `onChange(of: selectedURL)`에서 비동기 분석을 시작한다.
  - 앱은 SwiftUI `WindowGroup`을 사용하며, 서비스 핸들러가 창 활성화 요청을 보내는 시점과 SwiftUI가 새 파일 상태를 반영하고 실제 창을 준비하는 시점 사이에 비동기/런루프 순서 차이가 있을 수 있다.
- 코드 분석 판정: 현재 서비스 핸들러에 전면 표시 요청은 이미 존재한다. 따라서 단순히 `activate` 호출을 추가하는 것으로 해결되는 문제가 아니다. 즉시 실행되는 창 탐색/전면화가 SwiftUI 상태 전달 및 창 준비보다 앞설 가능성을 우선 조사한다. 이는 소스 기반 가설이며 macOS GUI에서 원인이 재현·확정된 것은 아니다.
- 별도 실행 대상 혼선:
  - 동일 Bundle ID `com.neulbo.media-info`를 가진 앱 10개 경로가 Spotlight에서 발견됨.
  - 사용자 재현으로 Downloads 7이 Finder 서비스 선택 시 실행된 사례가 있다.
  - 해시 비교에서 현재 Release와 Finder Test 앱 실행 파일은 동일, Downloads 7 및 다른 구형 앱은 서로 다른 세대의 바이너리임이 확인됐다.
  - 이번에 수집한 프로세스 목록은 MediaInfo 앱 경로를 식별하지 못했으며, Finder 서비스 제공자 경로는 여전히 미확정이다.
- 사용자 Mac에서 확인된 기능/품질:
  - 합성 WAV 번들 MediaInfo 분석 smoke test PASS.
  - 앱 번들 ad-hoc strict signature 검증 PASS.
  - 실제 미디어 파일 정보 표시 PASS (사용자 보고).
  - Finder 서비스 실행 후 정보창 표시 PASS (사용자 보고).
  - 앱이 처음부터 전면에 표시되는 동작은 미해결.
- 배포/완성도 미완료:
  - Developer ID 서명, Hardened Runtime 배포 서명 및 notarization 미완료.
  - DMG 배포 패키지 및 공개 릴리스 미완료.
  - 대표 포맷별 실제 파일 회귀 테스트와 Finder cold-launch/다중 파일 전환 테스트 매트릭스 미완료.
  - 다중 파일 비교 및 환경설정 기능은 구현/검증 범위 밖의 후속 기능.
- 다음 엔지니어링 작업:
  1. Finder 서비스 요청 처리 후 앱 상태 업데이트와 창 활성화/전면화가 같은 순간에 실행되지 않도록 런루프 이후 시점에서 순서를 보장하는 변경을 별도 브랜치에서 구현한다.
  2. CI 빌드/테스트를 실행하고 결과를 확인한다.
  3. 사용자의 Mac에서 최신 Release 앱을 다시 빌드해 cold-launch Finder GUI 테스트를 진행한다.
  4. 서비스 제공자 경로를 특정한 뒤에만 중복 앱 정리 및 서비스 등록 정돈을 수행한다.
- 안전 제한: 앱 복사본 삭제/이동, Launch Services 전체 초기화, 임의 서비스 재등록은 실제 서비스 제공자 경로를 특정하기 전까지 하지 않는다.
- 판정: **CORE FILE-TO-INFO FLOW CONFIRMED BY USER / FOREGROUND PRESENTATION ISSUE OPEN / DUPLICATE APP DISPATCH ISSUE OPEN / DISTRIBUTION NOT READY**.


### MAC-FINDER-FOREGROUND-FIX-CANDIDATE-001 — 서비스 요청 후 창 전면화 지연 처리

- 날짜: 2026-11-30 (JST)
- 별도 브랜치: `fix/finder-service-window-foreground`.
- 변경 파일: `Sources/NeulboMediaInfo/MediaInfoAppDelegate.swift`.
- 변경 내용:
  - Finder Services 및 일반 `openFiles` 요청에서 파일 상태를 먼저 갱신한 뒤 `DispatchQueue.main.async`로 창 표시 작업을 다음 메인 큐 실행 시점에 예약.
  - 예약된 작업에서 앱 unhide/activate를 수행하고, key 가능 창을 찾아 `makeKeyAndOrderFront(nil)` 호출.
  - 기존의 즉시 활성화/즉시 창 탐색 호출을 공통 메서드로 통합.
- 변경 의도: cold launch 시 Finder 서비스 요청 처리와 SwiftUI `WindowGroup`/상태 반영보다 창 탐색이 먼저 실행될 가능성을 줄인다.
- 검증 상태: 코드 변경 작성 완료. GitHub Actions 빌드/테스트 결과 및 사용자 Mac GUI 동작은 아직 확인 전.
- 주의: 이 변경은 전면 표시 문제의 원인을 확정하거나 해결을 보장하지 않는다. macOS에서 cold-launch Finder 서비스 호출로 검증하기 전까지 후보 수정으로만 취급한다.
- 판정: **IMPLEMENTED ON FEATURE BRANCH / CI PENDING / MAC FINDER COLD-LAUNCH VERIFICATION PENDING**.


### MAC-FINDER-FOREGROUND-FIX-PR10-001 — 창 전면화 후보 수정 CI 통과 및 main 병합

- 날짜: 2026-11-30 (JST)
- PR: [#10 Fix Finder service window foreground timing](https://github.com/neulbo00/neulbo-media-info/pull/10)
- PR head commit: `16ce5e376d27afc2ac366fd5076ad46bc2d71aba`.
- GitHub Actions run #140 / Run ID `46287528081`: **SUCCESS**.
- 단일 ARM64 build job의 모든 단계 성공:
  - Apple Silicon runner 확인
  - 빌드 도구 및 MediaInfo 런타임 설치
  - Xcode 프로젝트 생성 및 ARM64 앱 빌드
  - 번들 MediaInfo 런타임 검증
  - 합성 WAV 메타데이터 smoke test
  - 앱 번들 및 Finder Services 등록 검증
  - 앱 번들 서명 검증
  - Artifact 업로드
- PR #10은 2026-11-30에 squash merge 완료.
- Merge commit: `1464cd1045b6d9775ec611be13a3415a35e29c83`.
- CI Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15320472641`
  - SHA-256: `6cb4921eb83aad365de460f57c043327d5697f857d27fef1ffdfef7370427e4a`
  - 만료 예정: 2026-12-13 17:05:32 UTC.
- 사용자 조치: 동일 Bundle ID의 중복 앱 복사본들을 모두 삭제했다고 보고함. 삭제 대상의 정확한 경로 목록과 현재 남아 있는 앱 경로는 아직 확인되지 않음.
- 해석: 중복 앱 파일 삭제는 Finder Services 제공자 선택 혼선을 줄이는 정리 조치다. 다만 macOS Launch Services 데이터베이스의 이전 등록 기록까지 제거됐는지, 실제 Finder가 어떤 경로의 앱을 실행하는지는 별도 검증이 필요하다.
- 검증 한계: CI 성공은 실제 Mac에서 Finder cold launch 후 창이 전면에 표시되는지 증명하지 않는다. PR #10의 변경은 전면화 후보 수정이며, 최종 PASS는 사용자 Mac GUI 재현 후에만 기록한다.
- 다음:
  1. 최신 Artifact를 사용자 Mac에서 테스트용 단일 앱으로 설치/실행한다.
  2. 앱이 실행되지 않은 상태에서 Finder 우클릭 → `미디어 정보 보기` 실행.
  3. 정보창이 처음부터 전면에 표시되는지 확인.
  4. 다른 파일에 같은 서비스를 다시 실행해 파일 전환 여부 확인.
  5. 실패하면 실제 실행 앱 경로와 Launch Services 등록 상태를 별도 진단한다. 확인 전 Launch Services 전체 초기화는 하지 않는다.
- 판정: **PR #10 CI PASS / MERGED TO MAIN / DUPLICATE APP COPIES REPORTED DELETED BY USER / MAC FINDER FOREGROUND E2E PENDING**.


### MAC-APP-BRANDING-001 — 앱 버전 정보 및 전용 아이콘 추가

- 날짜: 2026-11-30 (JST)
- 사용자 요청: 앱 자체 버전 정보를 표시하고, 전문적인 전용 앱 아이콘을 제작해 실제 앱 번들에 적용.
- 버전 정책:
  - 초기 개발 버전: `0.1.0`
  - 빌드 번호: `1`
  - XcodeGen `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`으로 관리.
  - `Info.plist`의 `CFBundleShortVersionString` / `CFBundleVersion`에 주입되어 Finder 정보 가져오기에서도 표시되도록 구성.
  - 앱 메뉴의 About 패널과 사이드바 하단에도 앱 버전 및 빌드 번호 표시.
  - MediaInfo 엔진 버전과 앱 버전을 혼동하지 않도록 별도 항목으로 구분.
- 아이콘:
  - 영상 필름 프레임, 재생 심볼, 돋보기 및 오디오 레벨 미터를 조합한 네이비/시안 계열 macOS 아이콘 디자인.
  - 원본 벡터: `Sources/NeulboMediaInfo/Resources/AppIcon.svg`.
  - `Scripts/generate-app-icon.swift`가 AppKit을 이용해 macOS AppIcon asset catalog용 PNG 크기 세트를 생성.
  - XcodeGen 설정에 `ASSETCATALOG_COMPILER_APPICON_NAME=AppIcon` 지정.
- CI workflow에서 XcodeGen 이전에 아이콘 생성 스크립트를 실행하도록 수정.
- 검증 상태: 코드/설정 반영 후 GitHub Actions 빌드에서 아이콘 컴파일, 앱 번들 버전 키, Finder Get Info 표시값을 확인할 예정. 사용자 Mac GUI의 아이콘 표시와 About 패널은 별도 확인 전까지 pending.
- 판정: **IMPLEMENTED ON FEATURE BRANCH / CI PENDING / MAC GUI BRANDING VERIFICATION PENDING**.


### MAC-APP-BRANDING-CI-001 — 버전/아이콘 구현 CI 통과 및 main 병합

- 날짜: 2026-11-30 (JST)
- PR: [#11 Add app version information and custom macOS icon](https://github.com/neulbo00/neulbo-media-info/pull/11).
- PR head: `d5329023ff0b71f5476b80c14c5110c74541cce3`.
- GitHub Actions run #144 / Run ID `46289415745`: **SUCCESS**.
- 성공한 단계:
  - Apple Silicon ARM64 runner 확인
  - 빌드 도구 및 MediaInfo 런타임 설치
  - AppKit 기반 AppIcon asset catalog 생성
  - XcodeGen 프로젝트 생성
  - ARM64 앱 빌드
  - 독립형 MediaInfo 런타임 스테이징 및 검증
  - 합성 WAV MediaInfo 분석 smoke test
  - 앱 Bundle ID / Finder Services / 버전 / 아이콘 이름 검사
  - 앱 번들 ad-hoc 서명 및 검증
  - 최종 Artifact 업로드
- CI 검사 값:
  - `CFBundleShortVersionString=0.1.0`
  - `CFBundleVersion=1`
  - `CFBundleIconName=AppIcon`
  - 컴파일된 `Contents/Resources/Assets.car` 존재 확인
- PR #11 squash merge 완료.
- Merge commit: `2baebae664aaa254ece4100947ab5255e0124d8d`.
- CI Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15320903519`
  - SHA-256: `5785e6d0fd1a3ffeb6de9bbf96724de00e3d80ac6964bb7809feb66c01a86668`
  - 만료 예정: 2026-12-13 17:26:31 UTC.
- 앱 버전 표시 위치:
  - Finder 정보 가져오기용 번들 버전 키
  - 앱 메뉴의 About 패널
  - 메인 창 사이드바 하단의 APP VERSION / BUILD 라벨
- 아이콘 원본 SVG와 생성 스크립트를 저장소에 포함하고, CI 및 로컬 빌드 절차에서 PNG AppIcon asset catalog를 생성하도록 구성.
- 검증 범위/한계:
  - CI에서 SVG 로드, PNG 아이콘 세트 생성, asset catalog 컴파일, 최종 앱 번들 생성 및 버전/아이콘 메타데이터 검사를 통과.
  - 실제 사용자 Mac Finder Get Info 화면의 버전 문구, Dock/Finder 아이콘 렌더링, About 패널의 시각적 표시 및 아이콘 캐시는 아직 사용자 GUI 확인 전.
  - 앱 버전 0.1.0은 개발 초기 버전이며 MediaInfo 엔진 버전과는 별도.
- 다음: 최신 Actions Artifact를 사용자 Mac에서 실행하고 Finder의 정보 가져오기, 앱 About 패널, Dock/Finder 아이콘 및 사이드바 버전 표시를 확인한다.
- 판정: **APP VERSION METADATA / ABOUT PANEL CODE / SIDEBAR VERSION LABEL / CUSTOM APP ICON ASSET / ARM64 CI PASS / MERGED TO MAIN / MAC GUI VISUAL CHECK PENDING**.


### MAC-FINDER-FOREGROUND-RETEST-002 — 최신 앱에서도 Finder 서비스 창 전면 표시 실패

- 날짜: 2026-11-30 (JST)
- 사용자 최신 테스트 보고: Finder에서 파일 우클릭 → `미디어 정보 보기` 실행 후 정보창은 표시되지만, 다른 창들보다 앞으로 나오지 않는 문제가 여전히 재현됨.
- PR #10의 main 병합 및 CI 성공에도 실제 사용자 Mac GUI에서 전면 표시 문제가 해결되지 않았음을 확인.
- 판정: **FOREGROUND PRESENTATION STILL FAILS IN USER GUI / PR #10 CANDIDATE DID NOT RESOLVE OBSERVED ISSUE**.
- 주의: 현재 서비스 요청이 실제로 어떤 앱 번들 경로/빌드에서 처리되는지는 기존 중복 Bundle ID 및 Launch Services 조사와 연결해 계속 확인해야 한다. 이번 보고만으로 실행 앱 경로를 확정하지 않는다.
- 다음: 서비스 요청 시점의 앱 활성화 상태, 실제 key/main window, WindowGroup 생성·표시 시점 및 Finder/Launch Services가 실행한 앱 경로를 함께 수집한다. 단순히 activate 호출을 반복 추가하지 않는다.

### MAC-UI-METADATA-ORDER-001 — 현재 메타데이터 표시 순서 코드 감사

- 날짜: 2026-11-30 (JST)
- main의 `MediaInfoCLIInspector.swift`, `MediaModels.swift`, `ContentView.swift`를 확인.
- 확인된 현재 규칙:
  - MediaInfo JSON의 `media.track` 배열을 순회하므로 트랙 종류/번호의 상위 순서는 MediaInfo 반환 배열 순서를 따른다.
  - 각 트랙의 `@` 접두어가 아닌 필드를 `.sorted()`로 정렬하므로 필드 순서는 중요도 기반이 아닌 키 이름의 알파벳순이다.
  - 필드 라벨은 underscore 및 camelCase를 기계적으로 변환한 뒤 `.capitalized` 처리한다.
  - 화면은 파일 크기/엔진/스트림 수 요약 뒤 트랙별 2열 Grid로 필드를 나열한다.
  - 원본 JSON은 pretty-printed 형태로 보존하고 DisclosureGroup에서 별도 표시한다.
- 결론: 현재 표시가 무작위인 것은 아니며, 필드별 알파벳순 정렬이다. 그러나 사용자가 읽는 순서와 중요도를 반영한 MediaInfo 스타일의 고정 표시 규칙은 아직 구현되지 않았다.
- 제품 방향 제안(아직 구현 전):
  1. General / Video / Audio / Text / Other 트랙 분류를 유지한다.
  2. 각 트랙 안에 핵심 요약(P0), 주요 기술 정보(P1), 추가 정보(P2)의 고정 순서를 정의한다.
  3. 파일/코덱별로 존재하지 않는 필드는 숨기고, 정의되지 않은 나머지 필드는 추가 정보 영역에 보존한다.
  4. 원본 JSON 전체 보기 기능은 유지해 데이터 손실을 방지한다.
  5. 여러 실제 포맷의 MediaInfo JSON을 대조한 뒤 필드 순서를 확정하고 테스트 fixture로 회귀 검증한다.
- 판정: **CURRENT FIELD ORDER RULE IDENTIFIED / USER-CENTRIC PRIORITY ORDER NOT IMPLEMENTED / DESIGN AND FIXTURE REVIEW REQUIRED**.


### MAC-UI-METADATA-DESIGN-RESEARCH-001 — MediaInfo 공식 표시 방식 및 항목 우선순위 조사

- 날짜: 2026-11-30 (JST)
- 사용자 확인: 최신 앱이 실제로 실행되는 것을 확인. Finder Services 실행 대상이 구형 앱인지 여부는 이번 표시 구성 조사와 별개로 처리.
- 조사한 공개 자료:
  - MediaArea 공식 MediaInfo 소개: General/Container, Video, Audio, Text, Chapters에 표시되는 대표 정보 범위.
  - MediaArea 공식 Screenshots: MXF 예제의 General, Video, Audio 다중 트랙, Text(EIA-608/EIA-708), Other(Time code) 출력 구조.
  - MediaArea 공식 Fields 사전: General, Video, Audio, Text, Other의 필드 의미 및 정의.
- 핵심 조사 결과:
  - MediaInfo는 파일 전체(General)와 개별 스트림(Video/Audio/Text/Other)을 분리한다.
  - 같은 종류의 스트림이 여러 개면 Audio #1, Audio #2처럼 각각 독립적으로 표시한다.
  - MXF 예제에서 타임코드는 Video 필드에만 두지 않고 Other 스트림으로도 표시한다.
  - 영상 기술 필드에는 포맷/코덱, 해상도, 프레임레이트, 색 공간, 크로마 서브샘플링, 비트 심도, 스캔 방식, 타임코드 등이 포함된다.
  - 오디오 필드에는 포맷/코덱, 채널 수/배치, 샘플레이트, 비트 심도, 비트레이트, 언어 등이 포함된다.
  - MediaArea 공식 소개: https://mediaarea.net/ko/MediaInfo
  - 공식 Screenshots: https://mediaarea.net/en/MediaInfo/Screenshots
  - 공식 Fields 사전: https://mediaarea.net/en/MediaInfo/Support/Fields
- 현재 앱 구현과 비교:
  - 현재 상위 트랙 순서는 MediaInfo JSON track 배열 순서.
  - 각 트랙의 필드는 키 알파벳순.
  - 화면은 2열 LazyVGrid 카드이며 고정 우선순위나 하위 그룹이 없다.
  - Raw JSON은 별도 DisclosureGroup으로 보존.
- 제안하는 표시 규칙(설계안, 아직 구현하지 않음):
  1. 섹션 순서: General → Video → Audio → Text → Other → Menu(존재할 때).
  2. 각 트랙은 개별 카드/섹션으로 유지하고 트랙 번호, ID, Language, Title, Default/Forced 등 식별 정보를 보존.
  3. General 우선순위: 파일명/경로, 컨테이너/상용 포맷, 크기, 재생시간, 전체 비트레이트, 대표 프레임레이트, 인코딩/작성 정보, 날짜 및 태그.
  4. Video 하위 그룹: Format & Codec → Dimensions & Aspect → Frame & Timecode → Color & HDR → Bitrate & Compression → Encoding details.
  5. Audio 하위 그룹: Format & Codec → Track identity & Language → Channels & Layout → Sampling & Bit depth → Bitrate & Compression → Duration/Delay/Encoding details.
  6. Text 하위 그룹: Format/Codec → Language/Title → Muxing mode → Default/Forced → 기타.
  7. Other/Menu는 타입에 맞는 필드를 보존하며 타임코드 및 챕터를 누락하지 않는다.
  8. 표시 레이아웃은 2열 임의 카드보다 정렬된 Key-Value 표를 우선 검토한다. 트랙별 접기/펼치기 및 추가 정보 접기를 지원한다.
  9. 필드가 없으면 표시하지 않는다. 값의 의미를 바꾸는 임의 추론/환산은 하지 않고, 단위 표기 및 사람이 읽기 쉬운 라벨만 일관되게 적용한다.
  10. 미리 정의하지 않은 필드는 버리지 않고 Additional information에 보존하며 Raw JSON은 계속 유지한다.
  11. 모든 필드는 포맷별 fixture를 통해 표시 여부, 순서, 값 보존을 회귀 테스트한다.
- 방송/영상 제작 관점에서 특히 중요하게 다룰 항목: MXF/QuickTime 컨테이너 프로파일, 코덱/상용 포맷명, 해상도, frame rate 및 mode, scan type/order, chroma subsampling, bit depth, color primaries/transfer/matrix, HDR, timecode source/start, audio channel count/layout, sample rate/bit depth, 다중 오디오/자막 트랙.
- 주의 및 한계:
  - 공식 Fields 사전은 필드 정의를 제공하지만 모든 포맷에서 모든 필드가 존재한다는 뜻은 아니다.
  - MediaInfo의 실제 GUI 모드별 화면과 우리 앱의 최종 디자인을 동일시하지 않는다. 이번 안은 공식 분류/필드/예제 출력에 기반한 앱 자체 UI 제안이다.
  - 채널 수만으로 채널별 실제 콘텐츠/마이크 소스를 추정하지 않는다.
  - TimeCode 정보는 데이터가 발견된 위치/스트림 유형을 존중하며 임의로 합치지 않는다.
- 판정: **OFFICIAL FIELD TAXONOMY AND MXF EXAMPLE REVIEWED / PROPOSED DISPLAY ORDER DOCUMENTED / IMPLEMENTATION NOT STARTED**.

### MAC-UI-METADATA-REVIEW-002 — 메타데이터 표시 설계 재검증 및 구현 전 보완사항 확정

- 날짜: 2026-11-30 (JST)
- 목적: 기존 `MAC-UI-METADATA-DESIGN-RESEARCH-001` 제안이 향후 포맷 추가 및 MediaInfo 엔진 업데이트에서 불필요한 UI 재작업을 만들지 않는지 재검증.
- 확인한 저장소 기준:
  - `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
  - `Sources/NeulboMediaInfo/MediaModels.swift`
  - `Sources/NeulboMediaInfo/ContentView.swift`
  - 최신 기준 브랜치: `main`.
- 외부 근거:
  - MediaArea 공식 Fields 사전: https://mediaarea.net/en/MediaInfo/Support/Fields
  - MediaInfo JSON/track 모델 참고: https://mediainfo.js.org/api/interface/GeneralTrack/
  - Menu track 필드 및 챕터 범위 참고: https://mediainfo.js.org/api/interface/MenuTrack/
  - 공식 Fields 사전은 페이지에 version 23.10 기준으로 표시되어 있으므로 필드 정의 참고 자료로 사용하되, 현재 번들 엔진 26.10의 전체 필드 목록과 동일하다고 가정하지 않는다.
- 재검증 결과 및 설계 보완:
  1. **트랙 유형 확장**:
     - MediaInfo의 유형은 General, Video, Audio, Text, Image, Menu, Other를 포함한다.
     - 현재 앱은 Image를 Video로 매핑하고 Menu를 Other로 매핑하므로 원본 유형 구분을 잃는다.
     - 향후 모델은 Image와 Menu를 별도 유형으로 보존하고, 알 수 없는 @type도 원본 문자열을 보존한 채 미분류/기타 fallback으로 표시한다.
     - Subtitle은 MediaInfo의 독립 표준 @type이라고 가정하지 않고 Text 계열 표시 이름/별칭으로 처리한다.
  2. **트랙 번호와 순서**:
     - @typeorder가 있으면 같은 유형 내 순번으로 사용한다.
     - @typeorder가 없을 때 전체 track 배열의 index를 번호로 사용하지 않는다. 유형별 fallback 순번을 별도로 부여한다.
     - UI에서 General → Video → Audio → Text → Image → Menu → Other 순으로 그룹화하더라도, 같은 유형 내 MediaInfo 원본 배열 순서는 보존한다.
     - 원본 track 배열 인덱스와 @typeorder는 별도 데이터로 보존해 디버깅 및 향후 비교 기능에 활용할 수 있게 한다.
  3. **필드 식별자와 표시 라벨 분리**:
     - 필드 매칭/정렬은 MediaInfo가 반환한 원본 키를 기준으로 한다. 표시용 한국어/영어 라벨과 원본 키를 하나의 문자열로 합치지 않는다.
     - 현재의 `.capitalized` 자동 라벨링은 ID, GOP, HDR, PCM, AVC, HEVC, DAR/PAR 등 약어를 훼손할 수 있으므로 제거 대상.
     - 알려진 필드만 명시적 라벨 사전으로 표시하고, 모르는 키는 원본 키를 안전하게 사람이 읽을 수 있게 표시한다.
     - 공백/underscore 등 표기 차이를 가진 키를 정규화할 때 원본 키를 덮어쓰지 않고 별칭 매칭만 수행한다.
  4. **고정 우선순위 + 열린 필드 구조**:
     - P0/P1/P2 및 하위 그룹은 화면 표시 순서에만 사용한다. MediaInfo 필드 전체를 사전 정의하거나 허용 목록으로 제한하지 않는다.
     - 각 트랙의 원본 필드를 보존한 뒤, 알려진 키는 유형별 순서표에 배치하고 나머지는 Additional information에 빠짐없이 배치한다.
     - 필드가 없는 경우 숨긴다. 중복 표시나 임의 계산을 피하고, 같은 원본 필드는 한 위치에만 표시한다.
     - 추가 정보 영역의 정렬은 결정적으로 유지하되, 원본 필드 데이터 자체는 변경하지 않는다.
  5. **값 보존과 긴/구조화 데이터 처리**:
     - 현재 모델은 값을 문자열화하며 배열/객체도 JSON 문자열 하나로 표시한다. 향후 모델에서는 원본 JSON 값 또는 동등한 typed representation을 보존하고, UI용 문자열은 별도 생성한다.
     - Cover_Data 같은 Base64 데이터, extra 등 중첩 객체, 긴 Inform/설정 문자열은 기본 화면을 과도하게 늘리지 않도록 접힌 상세/미리보기로 표시할 수 있게 한다. 단, 원본 데이터는 제거하지 않는다.
     - MediaInfo가 제공한 수치 문자열/정밀도를 임의 반올림하거나 단위 변환해 원본 의미를 바꾸지 않는다. 사람이 읽는 단위가 필요하면 원본 값과 표시 변환을 분리한다.
  6. **중복 및 출처 표시**:
     - 현재 상단 FILE SIZE 요약과 General의 FileSize가 중복될 수 있다. 최종 UI에서는 같은 값을 중복 노출하지 않도록 요약 카드와 General 필드의 역할을 먼저 정한다.
     - 앱 버전과 MediaInfo 엔진 버전은 별도 정보로 유지한다.
     - 경로/파일명은 Finder에서 선택한 실제 URL을 기준으로 표시하고 General CompleteName과 중복될 때 하나는 요약, 하나는 상세로 역할을 분리한다.
  7. **테스트 전략**:
     - 기존 합성 MOV/MP4/MXF 6개 CLI 테스트(6/6 PASS)는 CLI JSON 생성 검증이지 UI 필드 매핑/순서 검증은 아니다.
     - UI 구현 전 JSON fixture 기반 단위 테스트를 추가해 유형 분류, 유형별 트랙 번호 fallback, 필드 우선순위, 미등록 필드 보존, 빈 값 제외, 원본 값 보존을 검증한다.
     - 대표 통합 포맷은 MXF(복수 Audio/Other timecode), ProRes MOV, H.264/AAC MP4, MTS/M2TS, WAV, 정지 이미지, 자막/챕터가 있는 파일, HDR 또는 색상 메타데이터 포함 파일을 단계적으로 확보한다.
     - 실제 파일 fixture가 확보되지 않은 항목은 미검증으로 남기며, 합성 파일 결과를 실제 방송 원본 호환성으로 확대 해석하지 않는다.
- 최종 설계 결정:
  - 기존 섹션/우선순위/Key-Value 표시 방향은 유지한다.
  - 단, Image/Menu/미지 유형 보존, 유형별 트랙 번호, 원본 키 기반 매핑, typed value 보존, unknown-field fallback, 긴 값 접기, 중복 방지 및 fixture 기반 테스트를 구현 전 필수 설계 조건으로 추가한다.
  - 이 조건을 반영하면 향후 포맷/필드 추가 시 핵심 UI를 수정하지 않고 Additional information fallback으로 우선 수용할 수 있다.
- 작업 범위:
  - 이번 단계는 설계 재검증 및 작업 일지 기록만 수행.
  - Swift 코드, UI, 프로젝트 설정은 수정하지 않았다.
- 판정: **DESIGN REVIEW COMPLETE / EXISTING DIRECTION RETAINED WITH REQUIRED SAFETY REFINEMENTS / NO CODE CHANGE REQUIRED AT THIS STAGE**.


### MAC-RUST-MEDIA-CORE-FOUNDATION-001 — Rust 분석 코어 독립 모듈 1차 구현

- 날짜: 2026-11-30 (JST)
- 사용자 승인: 앞선 Rust 전환 재검증 결과에 따라 Swift/macOS 앱은 유지하고, MediaInfo JSON 처리 및 정규화 계층부터 Rust로 분리하는 방향으로 진행.
- 작업 브랜치: `feat/rust-media-core-foundation`.
- main 기준 커밋: `3ae64a00ee0cde152bc1314c7f8bfca0714de383`.
- 추가 파일:
  - `rust-media-core/Cargo.toml`
  - `rust-media-core/src/lib.rs`
  - `rust-media-core/README.md`
  - `.github/workflows/rust-media-core.yml`
- 구현 범위:
  1. serde/serde_json 기반 독립 Rust 라이브러리 생성.
  2. MediaInfo JSON root 및 원본 track 객체를 보존하는 typed data model.
  3. General / Video / Audio / Text / Image / Menu / Other / Unknown 트랙 분류.
  4. @typeorder 우선, 없으면 유형별 fallback 순번 사용.
  5. General → Video → Audio → Text → Image → Menu → Other → Unknown 순서로 그룹화하고, 동일 유형 안에서는 원본 배열 순서 보존.
  6. 원본 필드 키, 표시 라벨, 원본 JSON 값, 우선순위를 분리.
  7. 일부 대표 필드에만 표시 우선순위를 부여하고, 나머지 필드는 Additional information 대상으로 보존.
  8. null/빈 문자열도 모델에서 제거하지 않고 UI가 표시 여부를 결정하도록 함.
  9. 잘못된 JSON 구조에 대해 구체적인 ParseError 반환.
- 단위 테스트 작성:
  - 유형 그룹화 및 동일 유형 원본 순서
  - 유형별 fallback 트랙 번호
  - @typeorder 우선
  - 알려진 필드 우선순위 및 미등록 필드 보존
  - 원본 JSON 값 유형과 미지 트랙 보존
  - Image/Menu 분리
  - 잘못된 JSON 구조 오류
- CI:
  - Rust 전용 GitHub Actions workflow 추가.
  - Ubuntu runner에서 stable Rust 설치, cargo fmt 검사, cargo test, release build 실행.
  - 기존 macOS 앱 빌드 workflow는 수정하지 않음.
- 의도적으로 아직 하지 않은 작업:
  - SwiftUI, Finder Services, AppKit 코드 변경 없음.
  - MediaInfo CLI / MediaInfoLib 교체 없음.
  - Rust와 Swift FFI 연결 없음. 데이터 모델 및 회귀 테스트를 먼저 안정화한 뒤 UniFFI 또는 C ABI를 선택한다.
  - 실제 미디어 샘플에서 나온 MediaInfo JSON fixture 비교는 후속 단계.
- 검증 한계:
  - 현재 작업 컨테이너에는 rustc/cargo가 설치되어 있지 않아 로컬 Rust 컴파일/테스트를 실행하지 못함.
  - GitHub Actions 결과가 나오기 전까지 Rust 빌드 및 테스트 PASS로 간주하지 않는다.
  - CI 성공도 Rust parser 자체의 fixture 단위 검증이며 Swift 앱과의 통합 성공을 의미하지 않는다.
- 다음:
  1. PR CI에서 format/test/release build 결과 확인 및 실패 수정.
  2. 사용자 Mac 또는 CI에서 수집한 실제 MediaInfo JSON fixture(MXF/MOV/MP4/WAV 등)로 테스트 추가.
  3. Swift 모델과 Rust public API 계약 확정.
  4. 계약 안정화 후 UniFFI/C ABI로 연결하고, 기존 Swift parser와 결과 비교.
- 판정: **RUST CORE FOUNDATION IMPLEMENTED ON FEATURE BRANCH / LOCAL TOOLCHAIN UNAVAILABLE / GITHUB ACTIONS AND SWIFT INTEGRATION PENDING**.


### MAC-RUST-MEDIA-CORE-CI-REVIEW-001 — Rust 형식 오류 수정 및 PR CI 재검증

- 날짜: 2026-11-30 (JST)
- 대상 PR: [#12 Add Rust media core foundation](https://github.com/neulbo00/neulbo-media-info/pull/12).
- 최초 Rust workflow:
  - Run ID: `46418843614`
  - 결과: **FAIL**
  - 실패 단계: `cargo fmt --all -- --check`
  - 원인: Rust 소스의 enum/match arm, struct 초기화, 체이닝 및 테스트 assertion이 rustfmt 표준 형식과 일치하지 않음.
  - 단위 테스트와 release build는 선행 형식 검사 실패로 실행되지 않음.
- 수정:
  - GitHub Actions의 stable Rust/rustfmt로 `rust-media-core/src/lib.rs` 전체를 포맷한 결과를 소스에 반영.
  - 테스트나 데이터 처리 로직은 의도적으로 변경하지 않음.
  - CI workflow는 임시 진단 단계를 제거하고 strict `cargo fmt --all -- --check` 방식으로 복구.
- 포맷된 working tree에서 수행한 검증:
  - Rust workflow Run ID: `46420298794`
  - rustfmt 적용 및 재검사: **PASS**
  - `cargo test --all-targets`: **PASS**
  - `cargo build --release`: **PASS**
  - 주의: 해당 실행은 runner 내부에서 rustfmt를 적용한 뒤 검증한 결과이므로, 포맷 결과를 커밋한 현재 HEAD에 대한 최종 strict CI 결과와 구분한다.
- macOS Build:
  - Run ID: `46418843987`
  - 결과: **SUCCESS**
  - 기존 Swift/macOS 앱 빌드 경로가 이 PR 변경으로 깨지지 않았음을 CI에서 확인.
- 현재 판정:
  - Rust 소스 포맷 수정 커밋: `5c25b1490c96565fc50f51552478833b1a86ea57`.
  - Strict rustfmt workflow 복구 커밋: `73cfe9e18f858e8c8e22e16f6d9306934718b6cb`.
  - 최종 strict CI는 이 최신 HEAD에서 다시 실행 중이며, 결과 확인 전 PR 병합하지 않는다.
- 검증 한계:
  - GitHub Linux runner의 Rust 단위 테스트 및 release build는 Swift ↔ Rust FFI, MediaInfo 실제 파일 fixture, macOS 앱 통합을 검증하지 않는다.
  - Rust 코어는 여전히 Swift 앱에 연결되지 않은 독립 라이브러리다.
- 다음:
  1. 최신 HEAD의 Rust strict format/test/release CI와 macOS Build 결과 확인.
  2. PR diff 및 work log를 다시 검토.
  3. 모든 GitHub 검증이 통과하면 PR #12를 squash merge하고 main 작업 일지에 결과 반영.
  4. 이후 실제 MediaInfo JSON fixture를 확보해 parser 계약을 검증한 뒤 FFI 설계를 진행.


### MAC-RUST-MEDIA-CORE-REVIEW-002 — 미분류 트랙 순번 예외 수정 및 최종 Rust 검증

- 날짜: 2026-11-30 (JST)
- 코드 리뷰에서 발견한 예외:
  - JSON의 `media.track` 배열에 객체가 아닌 값(null, 숫자, 문자열 등)이 여러 개 포함되면 기존 구현은 모두 `Unknown #1`로 표시할 수 있었음.
  - 이 경우 미분류 트랙 제목이 중복되어 UI 식별에 문제가 생길 수 있음.
- 수정:
  - 객체가 아닌 track 항목도 `Unknown` fallback counter를 공유해 순번이 증가하도록 수정.
  - 회귀 테스트 `non_object_tracks_receive_unique_fallback_titles` 추가.
  - JSON 파싱 오류, `media.track` 누락, 빈 track 배열 오류 테스트를 보강.
- 검증 이력:
  - 첫 추가 테스트 commit `4ee03f9d0458741bb885dd7cef7c070352997d09`의 CI는 새 테스트 한 줄의 rustfmt 줄바꿈 불일치로 Format check 단계에서 실패. 테스트 실행은 생략됨.
  - rustfmt 요구 형식으로 수정한 commit: `86379255845c8added11e4518189ed2316cae545`.
  - 최종 Rust workflow Run ID: `46420912709` — **SUCCESS**.
  - 최종 단계:
    - `cargo fmt --all -- --check`: PASS
    - `cargo test --all-targets`: PASS, **8 passed / 0 failed**
    - `cargo build --release`: PASS
  - 이전 포맷 적용 working tree의 테스트 결과와 구분해, 위 결과는 포맷 수정과 회귀 테스트가 커밋된 PR HEAD에서 수행한 strict CI 결과임.
- macOS Build:
  - 최신 HEAD Run ID `46420912842`는 조회 시점에 pending 상태.
  - 같은 Rust 변경사항을 포함하고 Swift/macOS 앱 코드는 동일한 이전 Run ID `46420535494`에서 macOS Build **SUCCESS** 확인.
  - Rust 코어는 Xcode 프로젝트에 아직 연결되지 않았으므로 해당 변경은 macOS 앱 타깃의 소스/빌드 설정을 수정하지 않음.
  - 최신 HEAD의 macOS Build 완료 여부는 별도로 추적하며, pending을 PASS로 간주하지 않는다.
- 현재 판정:
  - Rust parser foundation / formatting / 8 unit tests / release build: **PASS**.
  - Swift ↔ Rust 통합 및 실제 MediaInfo JSON fixture 회귀: **NOT IMPLEMENTED / NOT TESTED**.
  - Finder Services / 창 전면 표시 GUI: 이번 PR 범위 밖이며 사용자 Mac 검증 필요.
- 다음:
  1. PR #12 최종 diff 및 CI 상태 확인.
  2. GitHub 검증을 마친 뒤 squash merge.
  3. 실제 MXF/MOV/MP4/WAV MediaInfo JSON fixture 확보 및 회귀 테스트 추가.
  4. Rust 데이터 계약이 안정화된 뒤 UniFFI 또는 C ABI 연결 설계.


### MAC-RUST-MEDIA-CORE-MERGE-001 — Rust 분석 코어 1차 구현 main 병합

- 날짜: 2026-11-30 (JST)
- PR: [#12 Add Rust media core foundation](https://github.com/neulbo00/neulbo-media-info/pull/12).
- PR head: `ed033b16af15de98ff384d5cf9580c6058ee97d6`.
- 병합 방식: squash merge.
- Merge commit: `a16df176ae20a265234a911a75731dddbbed844e`.
- Rust 최종 검증:
  - Workflow Run ID: `46421131147` — **SUCCESS**.
  - `cargo fmt --all -- --check`: PASS.
  - `cargo test --all-targets`: **8 passed / 0 failed**.
  - `cargo build --release`: PASS.
- macOS 빌드 검증:
  - PR 초기 및 중간 커밋에서 macOS Build 성공 확인(Run ID `46418843987`, `46420298703`, `46420535494`).
  - 최종 PR HEAD에 대한 Run ID `46421131306`은 병합 시점에 pending 상태였으며 PASS로 간주하지 않음.
  - PR에는 Swift/AppKit/Xcode 프로젝트 파일 변경이 없고 Rust 코어는 아직 Xcode 프로젝트에 연결되지 않음. 다만 최신 HEAD의 별도 macOS workflow 결과는 pending으로 기록.
- 병합된 구현:
  - `rust-media-core/` 독립 Rust 라이브러리.
  - MediaInfo JSON 원본 root/track/field value 보존.
  - General / Video / Audio / Text / Image / Menu / Other / Unknown 분류.
  - 유형별 fallback 순번 및 `@typeorder` 보존.
  - 일부 대표 필드 우선순위 및 미등록 필드 보존.
  - malformed JSON 및 미분류/non-object track 회귀 테스트.
  - Rust 전용 GitHub Actions workflow.
- 변경하지 않은 기존 핵심:
  - SwiftUI/AppKit 앱과 Finder Services 코드.
  - 공식 MediaInfo CLI/MediaInfoLib 분석 엔진.
  - 앱 UI와 Swift 모델.
- 검증 한계:
  - Rust는 아직 앱의 분석 경로에서 호출되지 않음.
  - 실제 MXF/MOV/MP4/WAV에서 추출한 MediaInfo JSON fixture는 아직 없음.
  - Swift ↔ Rust FFI, 사용자 Mac에서의 앱 동작, Finder 메뉴 및 창 전면 표시를 검증한 PR이 아님.
- 다음 작업:
  1. 실제 MediaInfo JSON fixture 확보 및 포맷별 parser 회귀 테스트 추가.
  2. Swift 모델과 Rust public API 데이터 계약 확정.
  3. 기존 Swift parser와 Rust parser 결과를 비교.
  4. 계약 안정화 후 UniFFI 또는 C ABI 연결 검토.
  5. Finder Services 창 전면 표시 이슈는 별도 P0로 유지하고 실제 Mac GUI 검증으로 해결.
- 판정: **RUST MEDIA CORE FOUNDATION MERGED TO MAIN / STRICT RUST CI PASS / SWIFT INTEGRATION NOT STARTED / MACOS FINAL HEAD CI PENDING AT MERGE TIME**.


### MAC-RUST-MAIN-CI-001 — main 병합 후 Rust workflow 재검증

- 날짜: 2026-11-30 (JST)
- main 병합 커밋: `a16df176ae20a265234a911a75731dddbbed844e`.
- main push Rust workflow Run ID: `46421267731` — **SUCCESS**.
  - Format check: PASS.
  - Unit tests: PASS.
  - Release build: PASS.
- main push macOS Build Run ID: `46421268453` — 조회 시점 **QUEUED**. 아직 결과를 받지 못했으므로 PASS로 기록하지 않는다.
- 동일 PR의 macOS Build Run ID `46420535494`는 Swift/macOS 앱 코드가 동일한 선행 PR 커밋에서 **SUCCESS**였음. Rust 모듈은 Xcode 프로젝트에 포함되거나 연결되지 않음.
- 현재 판정: **MAIN RUST CI PASS / MAIN MACOS BUILD QUEUED / MACOS BUILD RESULT NOT YET VERIFIED**.


### MAC-XCODE-LOCAL-002 — 로컬 Xcode scheme 이름 불일치 진단

- 날짜: 2026-11-30 (JST)
- 사용자 환경: Xcode 27.2 / Build 27B52 / macOS 로컬 저장소 `$HOME/Developer/neulbo-media-info`.
- `git pull --ff-only`: **PASS**, main이 `e8fa191`까지 fast-forward.
- 사용자가 실행한 `xcodebuild -version`: **PASS**, Xcode 27.2 확인.
- 사용자가 지정한 scheme `neulbo MEDIA INFO`로 빌드: **FAIL**.
- 오류 원문: `The project named "neulbo-media-info" does not contain a scheme named "neulbo MEDIA INFO".`
- 원인: `project.yml`의 XcodeGen target 이름은 `NeulboMediaInfo`이며, CI workflow와 README도 scheme `NeulboMediaInfo`를 사용한다. `neulbo MEDIA INFO`는 앱의 PRODUCT_NAME/표시 이름이지 scheme 이름이 아니다.
- 판정: 이 오류는 Swift 컴파일 또는 앱 코드 실패를 의미하지 않는다. 잘못 지정한 scheme 이름으로 인해 빌드 단계에 진입하지 못한 것.
- 다음 로컬 검증:
  1. `swift Scripts/generate-app-icon.swift`
  2. `xcodegen generate`
  3. `xcodebuild -list -project neulbo-media-info.xcodeproj`로 scheme 확인
  4. `xcodebuild -project neulbo-media-info.xcodeproj -scheme NeulboMediaInfo -destination 'platform=macOS' build`
- 기존 generated `neulbo-media-info.xcodeproj`는 Git 관리 대상이 아니므로, `project.yml` 변경 후에는 XcodeGen으로 재생성해야 한다.


### MAC-UI-METADATA-IMPLEMENTATION-001 — 메타데이터 정보창 설계 반영

- 날짜: 2026-11-30 (JST)
- 작업 PR: [#14 Redesign metadata information window](https://github.com/neulbo00/neulbo-media-info/pull/14).
- 기준 설계: `MAC-UI-METADATA-REVIEW-002`. 사용자 승인 설계를 축약하지 않고 Swift 정보창에 반영.
- Swift 모델 및 MediaInfo CLI 매핑:
  1. General / Video / Audio / Text / Image / Menu / Other / Unknown 유형을 분리. Image와 Menu를 기존 Video/Other에 합치지 않음.
  2. `@typeorder`를 우선 사용하고 없으면 유형별 fallback 순번 사용. 원본 배열 index, 원본 type, typeorder를 모델에 보존.
  3. 원본 MediaInfo field key와 표시 label을 분리. 알려진 키만 명시적 라벨 사전으로 처리하고, 미등록 키는 원본 키 그대로 Additional information에 보존.
  4. 알려진 필드는 유형별 표시 그룹/순서로 정렬하고, 미등록 필드는 결정적인 키 순서로 Additional information에 배치. 필드 목록은 allow-list로 제한하지 않음.
  5. 원본 값은 string/number/boolean/object/array/null의 typed representation으로 보존하고 UI 문자열은 별도 생성. 빈 값은 기본 화면에서 숨기되 원본 JSON은 유지.
  6. General은 기본 펼침, 개별 미디어 트랙은 독립 접힘. Additional information 및 Raw MediaInfo JSON은 접힌 상태로 제공.
  7. 임의 2열 카드 대신 순서가 있는 Key-Value 행으로 변경. 긴 문자열/중첩 JSON은 미리보기 후 전체 값을 펼칠 수 있게 함.
  8. 상단 FILE SIZE 중복 요약 제거. 파일명은 선택한 Finder URL을 상단 제목으로 표시하고 General의 CompleteName은 상세 필드로 유지. 앱 버전/빌드와 MediaInfo 엔진 버전은 구분.
  9. AVFoundation fallback의 기존 데이터 생성 방식과 호환 initializer를 유지.
- 변경 파일:
  - `Sources/NeulboMediaInfo/MediaModels.swift`
  - `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
  - `Sources/NeulboMediaInfo/ContentView.swift`
- 검증 상태:
  - GitHub PR 생성 완료. macOS Build CI 결과 확인 전.
  - 사용자의 Mac에서 실제 창 UI, MXF/MOV/MP4/WAV 등의 대표 파일 결과를 확인하지 않았으므로 동작 검증 완료로 간주하지 않음.
  - Rust core의 8개 테스트는 별도 parser 테스트이며 Swift UI/CLI adapter 검증을 대체하지 않음. Rust와 Swift FFI 통합도 여전히 미구현.
- 후속 검증:
  1. PR #14 macOS Build 결과 확인 및 컴파일 오류 수정.
  2. 사용자의 Mac에서 Release 빌드 후 Finder 우클릭 서비스로 정보창 표시 확인.
  3. 실제 MediaInfo JSON fixture를 확보하고 Swift 매핑/정렬/원본 값 보존 테스트 추가.
  4. General P0/P1 및 각 트랙 하위 그룹의 우선순위를 실제 MediaInfo 출력과 대조해 보완.
- 판정: **SWIFT METADATA UI IMPLEMENTED ON PR BRANCH / CI AND REAL-MEDIA GUI VERIFICATION PENDING**.


### MAC-UI-METADATA-CI-001 — 메타데이터 정보창 PR CI 통과 및 병합
- 날짜: 2026-11-30
- 대상: PR #14 `feat/metadata-info-window-layout`
- 검증: GitHub Actions `macOS Build` run #167 (run ID `46432101574`, commit `62d4c50c450700d69ae7a762e888b83dc6570210`) **SUCCESS**.
- 조치: PR #14를 squash merge하여 `main`에 반영.
- 병합 커밋: `94e940a43e27ae27b7a281747a22dbc355a4206c`.
- 후속: 로컬 작업 트리 동기화 전 기존 미추적 생성 파일을 보존하고 상태를 확인한다. VFR 감지/경고 기능은 별도 기능 브랜치에서 설계·구현하며, MediaInfo의 프레임레이트 모드 메타데이터를 우선 사용한다. 값이 없거나 불명확한 경우 CFR로 추정하지 않고 Unknown으로 표시한다.


### MAC-VIDEO-VFR-DETECTION-001 — MediaInfo VFR 경고 기능 1차 구현
- 날짜: 2026-11-30 (JST)
- 작업 브랜치: `feat/vfr-detection-warning`.
- 목적: Video 트랙에서 MediaInfo가 명시적으로 가변 프레임레이트라고 보고한 경우에만 경고를 표시.
- 구현:
  1. `MediaFrameRateMode`에 Constant / Variable / Unknown 판정 상태를 정의.
  2. Video 트랙의 원본 `FrameRate_Mode` 필드만 읽어 판정. `Variable` / `VFR`은 Variable, `Constant` / `CFR`은 Constant로 매핑.
  3. 필드 누락, 빈 값, 미인식 문자열은 Unknown으로 유지. Unknown을 CFR로 추정하지 않음.
  4. Video 트랙 제목 옆에 Variable일 때만 주황색 `VARIABLE FRAME RATE` 경고 표시. Constant / Unknown에는 경고 배지를 표시하지 않음.
  5. 기존 MediaInfo 원본 필드 표시 및 Finder Services 흐름은 변경하지 않음.
- 변경 파일:
  - `Sources/NeulboMediaInfo/MediaModels.swift`
  - `Sources/NeulboMediaInfo/ContentView.swift`
- 검증:
  - GitHub Actions `macOS Build` run #170 (run ID `46436696018`, PR head `7267e8ab5179356cefe30ea725aca271ba4bee94`): **SUCCESS**.
  - PR diff 검토 완료. 실제 VFR/CFR 영상 샘플, MediaInfo 26.10의 필드 출력 변형, 사용자 Mac UI 표시 검증은 미완료.
  - 프레임별 timestamp 분석은 이번 범위에 포함하지 않음. 이번 1차 경고는 MediaInfo의 명시적 `FrameRate_Mode` 메타데이터만 사용.
- 판정: **IMPLEMENTED / MACOS CI PASS / REAL-MEDIA VERIFICATION PENDING**.


### MAC-VIDEO-VFR-MERGE-001 — VFR 경고 기능 CI 통과 및 main 병합
- 날짜: 2026-11-30 (JST)
- 대상: PR #15 `Add variable frame rate warning`.
- 검증: GitHub Actions `macOS Build` run #170 (run ID `46436696018`) **SUCCESS**.
- PR diff 검토: Video 트랙의 `FrameRate_Mode` 값만 판정에 사용하며, 누락/미인식 값은 Unknown으로 유지. Variable일 때만 경고 배지를 표시.
- 조치: PR #15 squash merge 완료.
- 병합 커밋: `ff0c9c80a306b4f55bb38708abbd7a9ab9b3ed46`.
- 미완료 검증: 실제 CFR/VFR 파일에서 MediaInfo 출력값과 UI 배지 표시 확인. 프레임별 timestamp 분석은 구현 범위 밖.
- 다음 작업: Finder 우클릭 서비스에서 정보창이 다른 창 뒤에 표시되는 문제를 macOS AppKit/Services 실행 흐름 관점에서 조사하고 해결. 이후 실제 미디어 fixture로 메타데이터 파서 및 표시 결과 검증.
- 판정: **MERGED TO MAIN / MACOS CI PASS / REAL-MEDIA AND FINDER GUI VERIFICATION PENDING**.


### MAC-FINDER-FOREGROUND-FIX-CANDIDATE-002 — 앱 활성화 및 실제 창 표시 상태 동기화
- 날짜: 2026-11-30 (JST)
- 작업 브랜치: `fix/finder-service-foreground-ordering-v2`.
- 배경:
  - PR #10의 지연 실행 후보 수정은 CI를 통과했지만, 사용자가 최신 앱에서도 Finder 서비스 창이 다른 창 뒤에 표시된다고 재현했다.
  - 기존 구현은 `activate(ignoringOtherApps: true)`와 `makeKeyAndOrderFront`를 한 번의 main-queue 지연 후 실행했으며, 앱 활성화 완료 및 SwiftUI 창 생성/표시 완료를 확인하지 않았다.
  - Apple 문서에서 `activate(ignoringOtherApps:)`는 Deprecated이며 `activate()` 사용을 안내한다. `activate()`는 활성화를 요청하지만 성공을 보장하지 않으므로, 앱 활성화와 창 표시 상태를 별도로 확인해야 한다.
  - Apple 문서상 `orderFrontRegardless()`는 앱이 비활성 상태여도 해당 창을 같은 window level의 전면으로 배치한다.
- 구현:
  1. `NSApplication.didBecomeActiveNotification` 및 `NSApplication.didUpdateNotification`을 관찰. 후자는 AppKit이 window update를 마친 시점에 게시됨.
  2. Finder Services / 일반 파일 열기 요청 후 pending 상태를 설정하고 `NSApp.activate()`를 요청.
  3. 앱 활성화와 key 가능한 실제 창의 visible 상태가 모두 확인된 시점에 창을 전면 배치.
  4. 앱이 아직 비활성 상태여도 `orderFrontRegardless()`로 시각적 전면 배치를 요청하고, 앱 활성화 후 `makeKeyAndOrderFront`로 key window 처리.
  5. 창 생성/표시가 서비스 요청보다 늦거나, 알림이 요청보다 먼저 발생한 경우를 모두 처리하도록 다음 main-queue 검사도 유지.
  6. 비활성 상태에서 `didUpdateNotification`이 반복되어도 `orderFrontRegardless()`를 요청당 한 번만 호출하도록 상태를 관리.
- 변경 파일: `Sources/NeulboMediaInfo/MediaInfoAppDelegate.swift`.
- 참고:
  - Apple `NSApplication.activate()`: https://developer.apple.com/documentation/appkit/nsapplication/activate()
  - Apple cooperative activation: https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation
  - Apple `NSWindow.orderFrontRegardless()`: https://developer.apple.com/documentation/appkit/nswindow/orderfrontregardless()
- 검증 상태:
  - 코드 변경 작성 완료. GitHub macOS Build CI 및 실제 macOS Finder cold-launch GUI 검증 전.
  - CI 성공은 창의 실제 전면 표시를 증명하지 않음. 사용자 Mac GUI 재현 전까지 해결 완료로 판정하지 않는다.
- 다음:
  1. macOS Build CI 및 정적 diff 검토.
  2. 통과 시 PR 병합.
  3. 사용자 Mac에서 앱 종료 상태의 Finder 우클릭 → 미디어 정보 보기 테스트. 성공 여부를 확인한 뒤에만 P0 종료.
- 판정: **IMPLEMENTED ON FEATURE BRANCH / CI PENDING / REAL FINDER GUI VERIFICATION REQUIRED**.


### MAC-FINDER-FOREGROUND-CI-FAILURE-001 — AppDelegate selector 이름 충돌 수정
- 날짜: 2026-11-30 (JST)
- 대상: PR #16, 최초 CI run #175 (run ID 46438818199).
- 실패 원인: `applicationDidBecomeActive(_ notification: Notification)` 메서드가 `NSApplicationDelegate`의 `applicationDidBecomeActive(_ sender: NSApplication)` 요구사항과 Objective-C selector 이름이 충돌하여 Swift 컴파일 실패.
- 수정: NotificationCenter observer 메서드를 `handleApplicationDidBecomeActive(_:)`로 변경하고 observer selector도 함께 갱신. AppDelegate 프로토콜 메서드와 알림 처리 메서드를 분리.
- 최초 CI에서 확인된 컴파일 오류를 기준으로 한 수정이며, 새 CI 결과는 아직 확인 전.
- 다음: 새 macOS Build CI 결과 확인. 성공 시 실제 Finder cold-launch GUI 검증을 위해 PR 병합.
- 판정: **COMPILE ERROR IDENTIFIED / FIX PUSHED / CI RETEST PENDING**.


### MAC-FINDER-FOREGROUND-CI-001 — Finder Services 창 전면 표시 개선 PR 병합
- 날짜: 2026-12-01 (JST)
- 대상 PR: [#16 Improve Finder service window foreground ordering](https://github.com/neulbo00/neulbo-media-info/pull/16).
- 최종 PR HEAD: `d3ab2f21281acd66326a278d28587a3265ff5715`.
- GitHub Actions macOS Build Run #177 (Run ID `46440910679`, rerun attempt 2): **SUCCESS**.
  - ARM64 앱 빌드: PASS.
  - 번들 MediaInfo 런타임 및 synthetic WAV 검사: PASS.
  - 앱 번들 및 Finder Services 등록 검사: PASS.
  - 앱 서명 및 서명 검증: PASS.
- 최초 Run #177 시도는 job cancellation으로 끝났으며, 재실행 attempt 2에서 동일 HEAD의 빌드가 성공했다. 취소를 컴파일 실패로 간주하지 않는다.
- 조치: PR #16 squash merge 완료.
- main 병합 커밋: `0a7c3ddafaa1a1c19483df0c36269a578bf2815c`.
- 구현 요지:
  - Finder Services/file open 요청 시 앱 활성화 및 정보창 표시를 pending 상태로 관리.
  - 앱 활성화/윈도우 업데이트 notification을 관찰해 표시 가능한 창이 준비된 뒤 전면 배치.
  - 비활성 상태에서 `orderFrontRegardless()`, 앱 활성화 후 `makeKeyAndOrderFront(nil)`를 사용.
- 검증 한계:
  - CI는 컴파일, 패키징, 런타임 포함, Services 등록, 서명을 검증했지만 실제 Finder에서 cold launch 후 다른 창보다 앞에 표시되는 GUI 동작을 증명하지 않는다.
  - PR #10의 선행 활성화 시도는 사용자 Mac에서 실패한 이력이 있으므로, 이번 변경도 실제 Mac 검증 전까지 해결 완료로 단정하지 않는다.
- 다음 단계: 사용자의 Mac에서 앱을 완전히 종료한 뒤 Finder에서 동영상 파일 우클릭 → “미디어 정보 보기”를 실행해 정보창이 다른 창보다 앞에 표시되는지 확인한다.
- 판정: **PR MERGED / LATEST MACOS CI PASS / REAL FINDER FOREGROUND GUI VERIFICATION PENDING**.


### CHECKPOINT-2026-12-01-001 — 최신 main CI 확인 및 다음 단계 재정렬

- 날짜: 2026-12-01 (JST)
- 기준 main 커밋: `fc747a06dac5875ef258e1052fe9665927aee9ba`.
- Actions #179 / Run ID `46446888374`, attempt 3: **SUCCESS**.
  - 최초 attempt 및 두 번째 attempt는 job cancellation으로 끝났으나, 세 번째 실행은 정상 완료.
  - ARM64 Release build, MediaInfo CLI/dylib staging 및 verification, synthetic WAV smoke test, Info.plist Finder Services 등록, app bundle signing/verification, Artifact upload 모두 PASS.
  - 취소된 attempt는 코드 테스트 실패로 간주하지 않는다.
- Artifact:
  - 이름: `neulbo-media-info-arm64`
  - ID: `15402021324`
  - SHA-256: `e2ae068ce29d9480d1e27b5a04ded48191a14878952c77129d146af5715b3df3`
  - 만료 예정: 2026-12-14 17:00:02 UTC.
- 저장소 정리:
  - 오래된 Finder 전면 표시 PR #13은 후속 PR #16의 병합으로 대체됐음을 댓글로 기록하고 close 처리.
  - PR #16은 main에 squash merge됐으며, 실제 Finder cold-launch GUI 검증은 여전히 사용자 Mac에서 필요.
- 최신 코드 확인:
  - `MediaInfoCLIInspector.swift`는 MediaInfo 자식 프로세스에 UTF-8 locale을 지정하고 stdout/stderr를 동시 캡처한다.
  - 비정상 종료 시 exit code와 stderr 진단을 포함하며, 빈 stdout/UTF-8/JSON root/media/track 오류를 구분한다.
  - 이전에 보고된 “stderr를 버린다”는 설명은 현재 main 코드에는 더 이상 해당하지 않는다. 해당 이슈는 진단 코드 개선으로 반영됐지만 실제 오류 원인이 해결됐다는 뜻은 아니다.
- 미해결 검증:
  - 새 Artifact를 사용자 Mac에서 실행한 Finder cold-launch/정보창 전면 표시.
  - Finder Services에서 복수 파일 전달.
  - 일본어 파일명 MOV/MP4/MXF의 UI 표시 및 실제 촬영 원본 파일.
- 다음 작업 결정:
  1. 새 Artifact를 별도 앱으로 설치해 Finder cold-launch 및 foreground 동작 확인.
  2. 합성 fixture 6개를 Finder Services로 테스트해 CLI 직접 분석 PASS와 UI 경로를 연결 검증.
  3. 실제 원본 파일에서 재현되면 진단 로그로 경로 전달, CLI 실행, JSON 파싱, UI 렌더링 중 실패 단계를 특정.
  4. Finder end-to-end가 안정화된 뒤 메타데이터 fixture 기반 Swift UI/model regression tests, Compare, Preferences 순서로 진행.
- 판정: **MAIN CI AND ARTIFACT PASS / PR #13 SUPERSEDED AND CLOSED / FINDER GUI END-TO-END PENDING**.


### CHECKPOINT-2026-12-01-002 — Finder 서비스 버전 혼재 재현 및 메타데이터 UI 가독성 검토

- 날짜: 2026-12-01 (JST)
- 사용자 실기기 테스트 결과:
  1. 새 Artifact 앱이 실행 중일 때 Finder 우클릭 → 새 버전 앱에서 파일 정보창이 열림.
  2. 새 버전의 정보창을 닫은 뒤 다시 Finder 우클릭 → 이전 버전 앱이 열리는 현상 재현.
  3. 따라서 Finder Services의 앱 등록/실행 대상이 일관되지 않으며, 버전 혼재 문제는 미해결 P0로 유지한다.
- 진단 원칙:
  - 아직 원인을 Launch Services 등록, 중복 설치 앱, 동일 bundle identifier/service port, 실행 중 프로세스 재사용 중 하나로 단정하지 않는다.
  - 앱 번들 식별자, 설치 경로, 서비스 등록 상태, 실행 프로세스 및 Finder Services 요청 전달 대상을 비교한 뒤 수정한다.
  - 이전 버전 앱을 임의 삭제하거나 등록 정보를 초기화하는 조치는 원인 확인 전 사용자에게 요구하지 않는다.
- 메타데이터 내용/검증 상태:
  - 현재 Swift UI는 MediaInfo CLI JSON을 기반으로 General 및 트랙 필드를 분류하고, 알려진 필드는 우선순위/그룹에 따라 표시하며 미등록 필드는 Additional information에 보존하는 구조다.
  - 원본 JSON은 별도 접힘 영역으로 제공하고, 값의 typed representation 및 원본 필드 키를 모델에 보존하도록 구현되어 있다.
  - 다만 현재 CI의 synthetic WAV smoke test는 CLI 실행/JSON 분석 경로의 기본 동작 확인이며, 모든 미디어 포맷/필드의 UI 표시 정확성을 검증한 것은 아니다.
  - Rust core의 8개 단위 테스트는 별도 라이브러리 테스트이며 Swift 앱에 연결되어 있지 않다. Swift UI/model 전체의 fixture 기반 회귀 테스트도 아직 추가되지 않았다.
  - 따라서 “설계한 원칙을 반영한 구현”은 맞지만 “실제 파일 전 범위에서 검증 완료”라고 표현하지 않는다.
- UI 가독성 피드백:
  - 사용자는 현재 정보창 글자가 작고 화면이 아쉽다고 평가했으며, 기본 폰트 크기를 더 키울 수 있는지 요청.
  - 현재 ContentView.swift의 주요 크기: 필드 라벨 11pt, 값 11pt, 그룹 라벨 9pt, 트랙 제목 14pt, 파일 제목 23pt.
  - 다음 UI 개선에서는 필드 라벨/값을 우선 13~14pt 수준으로 키우고, 트랙 제목/그룹 제목/행 간격/여백을 함께 조정해 정보 밀도와 가독성 균형을 재검토한다. 원본 데이터 내용이나 필드 우선순위는 변경하지 않는다.
- CI 상태:
  - docs-only main push Run #180 / ID `46468591010` (commit `582b33d879653282c460664bae211f75821d1992`): **SUCCESS**.
- 다음 우선순위:
  1. Finder 서비스가 새 버전과 이전 버전을 번갈아 여는 원인을 설치 경로/번들 식별자/서비스 등록/실행 프로세스 관점에서 조사하고 재현 조건을 문서화한다.
  2. 서비스 메뉴가 항상 의도한 단일 앱 번들을 실행하도록 수정하고, 앱 종료/재실행 및 반복 호출 테스트를 추가한다.
  3. 별도 브랜치에서 메타데이터 UI 폰트/간격을 개선하고 스크린샷으로 전후 비교한다.
  4. Swift 모델/표시 로직에 JSON fixture 기반 테스트를 추가해 트랙 유형, 필드 순서, unknown-field 보존, 빈 값, 긴/중첩 값, 원본 값 정확성을 검증한다.
- 판정: **FINDER SERVICE VERSION ROUTING INCONSISTENT / METADATA DESIGN IMPLEMENTED BUT FULL FORMAT-LEVEL UI VERIFICATION PENDING / TYPOGRAPHY IMPROVEMENT REQUESTED**.


### CHECKPOINT-2026-12-01-003 — 메타데이터 정보창 항목/우선순위 재감사

- 날짜: 2026-12-01 (JST)
- 감사 범위: main의 `ContentView.swift`, `MediaModels.swift`, `MediaInfoCLIInspector.swift`, `README.md`, 기존 메타데이터 설계 기록.
- 외부 기준:
  - MediaArea 공식 MediaInfo Fields: https://mediaarea.net/en/MediaInfo/Support/Fields (페이지 자체는 version 23.10 기준임을 명시).
  - SVT File Delivery to MAM / Archive Technical Specification v2.3 (2025-10-14): https://www.b2b.svt.se/download/18.12ba2c8119a76987fe52edf/1763392072064/Technical%20Specification%204%20-%20File%20Delivery%20to%20MAM%20%26%20Archive.pdf.
  - EBU QC Test Items: https://tech.ebu.ch/docs/qc/QC-table-IBC2014.pdf.
- 코드에서 재확인한 문제:
  1. 첫 화면의 주요 지표가 ENGINE / TRACKS로, 사용자가 파일의 기술 사양을 파악하는 데 직접적인 도움이 부족하다.
  2. General / Video / Audio의 핵심값을 한눈에 종합하는 cross-track overview가 없다.
  3. `MediaInspection.fileSize`는 계산되지만 현재 화면의 주요 요약에 사용되지 않는다.
  4. 실제 MediaInfo 필드 키와 우선순위 사전 간 alias 불일치가 확인됨:
     - 코드의 `commercialname` 매칭은 공식 필드 `Format_Commercial_IfAny`의 정규화 키 `formatcommercialifany`와 일치하지 않는다.
     - 코드의 `timecodeoffirstframe` / `timecodeoflastframe` 매칭은 공식 필드 `TimeCode_FirstFrame` / `TimeCode_LastFrame`와 일치하지 않는다.
     - General의 `WritingApplication` / `WritingLibrary` 우선순위는 공식 필드 사전의 `Encoded_Application` / `Encoded_Library`와 키가 다르다. MediaInfo 26.10 실제 JSON에서 alias/버전별 키를 fixture로 확인해야 한다.
     - `OverallBitRate_Mode`는 공식 필드 사전에 정의되어 있으나 현재 General 우선순위표에 없다.
  5. Other/Unknown 타입은 별도 그룹 설계가 부족해 Timecode/ancillary 데이터가 단순 Additional information으로 밀릴 수 있다.
  6. `--Full` 결과 전체를 읽는 것은 데이터 보존 측면에서 타당하지만, 기본 화면은 중요도 기반으로 재구성해야 한다.
  7. 폰트 11pt 및 고정 라벨 폭 178pt는 가독성/반응형 측면에서 개선 필요하나, 정보 위계 문제를 먼저 해결해야 한다.
- 제품 방향 재결정:
  - 파일 개요(파일명/크기/컨테이너/재생시간/전체 비트레이트/트랙 구성)를 첫 화면에 배치.
  - Video 및 Audio는 트랙별 핵심 요약을 제공하고, 여러 트랙을 합치지 않음.
  - Video 핵심: 코덱/프로파일, 래스터, frame rate/mode, scan, DAR/PAR, bit depth/chroma, color/HDR, bitrate/frame count, 실제 존재하는 timecode.
  - Audio 핵심: 코덱/프로파일, track identity/language, channels/layout, sample rate, bit depth, bitrate/mode, duration/delay.
  - Text/Image/Menu/Other/Unknown은 타입 특성에 맞춰 분리 보존.
  - 모든 원본 필드/typed value/raw JSON은 Technical details에 보존. 우선순위표를 데이터 허용 목록으로 사용하지 않음.
  - ENGINE 등 구현 진단 정보는 기본 미디어 요약에서 빼고 About/Diagnostics로 이동.
- 중요한 구분:
  - MediaInfo 메타데이터는 코덱/해상도/프레임레이트/색 태그/샘플레이트/채널 수 등의 선언/분석 결과를 보여준다.
  - Loudness/True Peak/Clipping, silence/dropout, A/V sync, 실제 video level, freeze/black frame, timecode continuity, decode corruption 등은 별도 신호 분석/QC 없이는 PASS로 판단할 수 없다.
  - 향후 QC 기능은 측정값/검사 방식/프로파일/임계값과 PASS-WARN-FAIL을 MediaInfo 메타데이터와 분리해야 한다.
- 검증 한계:
  - MediaArea 공식 필드 사전은 version 23.10 표기이므로 MediaInfo 26.10의 정확한 JSON key를 확정하는 유일한 근거로 사용하지 않는다.
  - 실제 26.10 JSON fixture를 확보하기 전에는 위 alias 차이를 코드 버그 후보로 기록하고, fixture로 최종 확정한다.
  - SVT 문서는 특정 방송사의 납품 규격 예시이며 모든 방송사/프로젝트에 적용되는 보편 규격으로 간주하지 않는다.
- 새 설계 문서: `docs/METADATA_REPORT_REAUDIT.md` (상세 항목/정보 위계/검증 corpus/구현 순서).
- CI: Run #180 (ID `46468591010`, commit `582b33d879653282c460664bae211f75821d1992`) 재조회 결과 **SUCCESS**.
- 이번 작업은 문서/설계 감사만 수행. Swift 코드, UI, Finder 서비스 동작은 수정하지 않음.
- 다음 구현 순서:
  1. MediaInfo 26.10 실제 JSON fixture 수집 및 alias 회귀 테스트.
  2. Overview-first UI와 트랙별 요약 구현.
  3. 폰트/반응형 Key-Value 행 개선.
  4. Swift model/presentation 회귀 테스트.
  5. Finder Services 구버전/신버전 라우팅 문제는 별도 P0로 독립 조사.
- 판정: **METADATA CONTENT RE-AUDITED / CURRENT PRESENTATION NEEDS HIERARCHY REDESIGN / APPLICATION CODE UNCHANGED**.

### CHECKPOINT-2026-12-01-004 — 메타데이터 재감사 문서 병합 및 구현 착수 조건 확정

- 날짜: 2026-12-01 (JST)
- 대상 PR: [#17 Re-audit metadata report content and information hierarchy](https://github.com/neulbo00/neulbo-media-info/pull/17).
- PR #17의 macOS Build CI job: **SUCCESS**. PR은 squash merge 완료.
- main 병합 커밋: `5ae1ba9c452b7bcadca9fac5d51c51aa3f149978`.
- 병합 내용:
  - `docs/METADATA_REPORT_REAUDIT.md` 추가.
  - 본 작업 일지에 CHECKPOINT-2026-12-01-003 추가.
  - 앱 코드, UI 및 Finder Services 동작은 변경하지 않음.
- 다음 구현 착수 조건:
  1. MediaInfo 26.10이 실제 미디어에서 출력한 Raw JSON을 fixture로 확보한다. 우선순위는 MXF OP-1a 또는 ProRes MOV이며, General / Video / Audio / Other(TimeCode) 트랙이 포함된 파일이 가장 유용하다.
  2. 실제 키 이름과 값으로 field alias, stream type/order, 원본 값 보존을 검증한다. 공식 23.10 필드 사전만으로 26.10 키를 확정하지 않는다.
  3. fixture 테스트를 추가한 뒤 Overview-first 화면을 별도 구현한다. Finder Services의 구버전/신버전 라우팅 P0와 섞지 않는다.
- 현재 코드에서 확인된 추가 사실:
  - Raw MediaInfo JSON은 정보창의 접힘 영역에 이미 표시되고 text selection이 활성화되어 있다. 따라서 fixture 수집을 위해 별도 Export 기능을 먼저 추가할 필요는 없다.
  - `MediaInspection.fileSize`는 존재하지만 현재 주요 화면 요약에 연결되지 않았다.
  - `ENGINE` / `TRACKS` 카드가 현재 첫 번째 요약 영역이다.
- 검증 한계:
  - 실제 26.10 JSON fixture는 아직 제공/수집되지 않았다.
  - 현재 alias mismatch는 공식 필드 사전과 코드의 비교에서 발견한 항목이며, 실제 26.10 출력 fixture를 통한 최종 판정 전이다.
- 판정: **PR #17 MERGED / DOCS CI PASS / METADATA UI IMPLEMENTATION BLOCKED ON REAL 26.10 FIXTURE / FINDER ROUTING P0 REMAINS SEPARATE**.

### CHECKPOINT-2026-12-01-005 — Finder Services가 구버전 앱으로 연결되는 현상 재확인

- 날짜: 2026-12-01 (JST)
- 사용자 재보고: Finder의 **미디어 정보 보기** 서비스가 여전히 구버전 앱으로 연결됨. 따라서 PR #16의 foreground ordering 변경은 이 라우팅 문제를 해결하지 못함.
- 최신 main 코드 재검토:
  - `Sources/NeulboMediaInfo/Info.plist`:
    - Bundle ID: `com.neulbo.media-info` (PRODUCT_BUNDLE_IDENTIFIER).
    - `NSServices`의 `NSPortName`: `neulbo MEDIA INFO`.
    - `NSMessage`: `analyzeService`.
    - 메뉴명: `미디어 정보 보기`.
  - `project.yml`에서도 Bundle ID가 `com.neulbo.media-info`로 고정.
  - `MediaInfoAppDelegate.applicationDidFinishLaunching`에서 `NSApp.servicesProvider = self`를 설정.
  - 앱의 표시/활성화 코드는 Finder 서비스 호출을 수신한 이후 실행되므로, 서비스 요청이 어느 앱 복사본으로 전달되는지 자체를 결정하지 않음.
- 핵심 조사 가설:
  - 구버전/신버전 앱 복사본이 동일한 Bundle ID와 동일한 NSPortName으로 등록되어 있을 수 있다.
  - Launch Services의 중복 앱 등록/서비스 제공자 선택이 구버전 연결의 원인 후보로 올라왔다.
  - 이는 코드와 사용자 증상에 근거한 가설이며, 사용자 Mac의 실제 앱 경로 및 Launch Services 등록 DB를 확인하기 전에는 확정 원인으로 기록하지 않는다.
- Apple 문서 확인:
  - NSServices / NSPortName은 서비스가 요청을 수신하는 포트 이름으로 정의됨.
  - Services 제공자는 Info.plist의 NSPortName과 동일한 이름으로 등록해야 함.
  - Launch Services는 앱 실행 및 문서/URL 연결, 앱 등록 정보를 관리함.
  - 참고: https://developer.apple.com/documentation/bundleresources/information-property-list/nsservices
  - 참고: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/SysServices/Articles/properties.html
  - 참고: https://developer.apple.com/documentation/coreservices/launch_services
- 조치 원칙:
  1. 기존 앱 복사본 삭제, Launch Services DB 초기화, 서비스 재등록 명령을 아직 실행하지 않는다.
  2. 사용자 Mac에 설치된 모든 앱 복사본의 경로, Bundle ID, 버전/build, 수정 시각을 읽기 전용으로 수집한다.
  3. Launch Services의 등록 정보에서 `com.neulbo.media-info` 및 `neulbo MEDIA INFO`가 어느 경로와 연결되는지 조사한다.
  4. 원인을 확인한 뒤 단일 canonical install 경로 및 업데이트 전략을 정하고, 필요하면 개발 빌드와 배포 빌드의 Bundle ID 분리 여부를 검토한다.
  5. 수정 후 앱 종료/재실행, Finder cold launch, 반복 서비스 호출에서 항상 동일한 버전이 연결되는지 사용자 Mac에서 검증한다.
- 코드 변경: 없음. PR #16의 foreground ordering 변경과 별개로 추적한다.
- 판정: **FINDER SERVICE VERSION ROUTING STILL FAILS / DUPLICATE APP REGISTRATION IS A LEADING HYPOTHESIS / READ-ONLY MAC DIAGNOSTICS REQUIRED / NO APP DELETION OR DATABASE RESET**.


### CHECKPOINT-2026-12-01-006 — 중복 Finder Services 등록 및 앱 복사본 진단 결과

- 날짜: 2026-12-01 (JST)
- 사용자 Mac에서 읽기 전용으로 수집한 결과:
  - 실제 검색 경로에서 앱 복사본 3개 확인:
    1. `~/Applications/neulbo MEDIA INFO - Finder Test.app`
    2. `~/Downloads/neulbo MEDIA INFO.app`
    3. `~/Downloads/neulbo MEDIA INFO 2.app`
  - 세 앱 모두 Bundle ID `com.neulbo.media-info`, Finder Services port `neulbo MEDIA INFO`를 사용.
  - Downloads의 두 앱은 버전 `0.1.0`, build `1`.
  - Finder Test 앱에서는 `CFBundleShortVersionString` 및 `CFBundleVersion` 값이 출력되지 않았음. 해당 앱의 실제 코드/빌드 정체는 추가 확인 필요.
- Launch Services `-dump` 결과:
  - 사용자 제공 출력에서 `미디어 정보 보기` 서비스 등록 항목 48건을 확인.
  - 관련 앱 등록 경로에 AppTranslocation 임시 경로, `~/.Trash` 안의 과거 앱, 프로젝트 `build` 출력물, Xcode `DerivedData` 출력물 및 위 Applications/Downloads 복사본이 포함됨.
  - AppTranslocation 경로 일부는 `Bundle node not found on disk` / `mount state: not mounted`로 표시되어 현재 접근 가능한 설치 앱이 아니라 과거/임시 등록 흔적일 수 있음.
  - 따라서 단순히 현재 디스크에 보이는 3개 복사본만이 아니라, 과거 실행/이동/삭제된 앱의 Launch Services 등록 흔적도 다수 누적되어 있음.
- 판정:
  - 같은 Bundle ID와 같은 NSPortName을 가진 여러 앱 복사본 및 다수의 서비스 등록이 실제로 확인됨.
  - 이는 Finder가 일관되지 않은 앱 복사본을 실행하는 현상을 설명할 수 있는 강한 원인 후보이며, 기존 가설의 근거가 크게 강화됨.
  - 다만 이 덤프만으로 Finder가 구체적으로 어느 등록 항목을 선택하는지, 구버전이 실제 어느 경로에서 실행되는지까지 확정할 수는 없음.
- 조치 원칙:
  1. 아직 앱 복사본 삭제, 휴지통 비우기, Launch Services DB 초기화, 강제 재등록을 수행하지 않는다.
  2. 다음 단계에서 사용자가 유지할 단일 정식 앱 경로를 정한다. 개발 산출물/Downloads 테스트 복사본과 정식 설치 앱을 구분한다.
  3. 정식 앱 한 개만 남긴 상태에서 해당 앱의 Bundle ID, version/build, NSPortName, 실제 실행 경로를 확인하고 Launch Services 등록을 정리하는 절차를 설계한다.
  4. 정리 후 Finder 서비스 메뉴의 반복 호출 및 앱 종료 상태 cold launch를 검증한다.
- 코드 변경: 없음. Finder 서비스 제공자 선택 문제의 진단 단계이며, PR #16의 창 전면 표시와는 별도 이슈.
- 판정: **DUPLICATE APP COPIES AND 48 SERVICE REGISTRATION ENTRIES CONFIRMED / EXACT SELECTED PROVIDER NOT YET IDENTIFIED / NO DELETION OR DATABASE RESET**.


### CHECKPOINT-2026-12-01-007 — 앱 버전과 빌드 번호 자동 관리 추가

- 날짜: 2026-12-01 (JST)
- 사용자 요청: 새 프로그램 빌드 때 버전 표기가 자동으로 구분/증가해야 하는지 확인하고, 가능한 자동화를 적용.
- 기존 상태 확인:
  - `project.yml`의 `MARKETING_VERSION`은 `0.1.0`, `CURRENT_PROJECT_VERSION`은 `1`로 고정되어 있었음.
  - `Info.plist`는 두 값을 각각 `CFBundleShortVersionString`과 `CFBundleVersion`에 연결하고 있음.
  - About 패널은 앱 버전과 Build 번호를 표시하고 있음.
  - 기존 CI workflow는 빌드 메타데이터 검증에서 앱 버전 `0.1.0`, Build `1`을 하드코딩해 다음 빌드 구분을 막고 있었음.
- 변경 사항(브랜치 `automation/version-build-number`):
  1. GitHub Actions 빌드 시 `CURRENT_PROJECT_VERSION`에 `GITHUB_RUN_NUMBER`를 주입. CI 실행마다 증가하는 빌드 번호를 사용.
  2. CI 검증은 앱 버전의 SemVer 형식(`major.minor.patch`)을 확인하고, 앱 번들의 Build 값이 해당 workflow run number와 정확히 같은지 확인하도록 변경.
  3. 로컬 Release 빌드용 `Scripts/build-local.sh` 추가. 현재 Git commit count를 Build 번호로 넣고, 빌드 후 앱 번들의 Version/Build 값을 출력.
  4. README의 빌드 및 버전 정책을 갱신.
- 버전 정책:
  - 사용자에게 보이는 제품 버전(`MARKETING_VERSION`)은 기능/수정/배포 범위를 판단해 의도적으로 올린다. 의미가 다른 버전을 자동 추측해 올리는 것은 피한다.
  - 빌드 번호(`CURRENT_PROJECT_VERSION`)는 CI에서 자동 증가하며, 로컬은 현재 Git revision 기준으로 재현 가능하게 생성한다. 같은 커밋을 다시 빌드하면 같은 번호가 유지된다.
  - Xcode GUI에서 직접 빌드하면 프로젝트 기본값 Build `1`이 사용될 수 있으므로, 고유한 로컬 테스트 빌드는 `bash Scripts/build-local.sh`를 사용한다.
- 검증 상태:
  - GitHub 파일 변경 내용 재조회 및 workflow/script/README의 변경 내용 확인 완료.
  - PR CI 실행 전이므로 실제 Xcode 빌드 및 plist 검증은 **PENDING**.
  - 로컬 사용자 Mac의 실행/설치/ Finder 라우팅은 이번 변경으로 검증하지 않았으며 해결된 것으로 간주하지 않음.
- 관련 변경 커밋:
  - Workflow: `c8f15ad549ae7b9f3c35490be84b588b8bf8ad7f`
  - README version policy: `69c50b4641be75885c6ff870ce23c0d6d7329af3`
  - Local build script: `2d6c4598fec22822b94ae66af97e6d66cda1ec44`
  - README build instructions: `(same branch, follow-up commit)`
- 판정: **BUILD NUMBER AUTOMATION IMPLEMENTED ON FEATURE BRANCH / CI VALIDATION PENDING / MARKETING VERSION REMAINS INTENTIONALLY MANAGED**.


### CHECKPOINT-2026-12-01-008 — 버전 자동화 CI 통과 및 main 병합

- 날짜: 2026-12-01 (JST)
- PR #18 `Automate app build numbering`의 GitHub Actions `macOS Build` 결과:
  - Workflow run: #187
  - 결과: **SUCCESS**
  - 실행: [GitHub Actions run #46544299187](https://github.com/neulbo00/neulbo-media-info/actions/runs/46544299187)
  - 앱 번들의 제품 버전 형식과 `CFBundleVersion == GITHUB_RUN_NUMBER` 검증을 포함한 전체 workflow 통과.
- PR #18 squash merge 완료:
  - PR: https://github.com/neulbo00/neulbo-media-info/pull/18
  - Merge commit: `83ab5daf58b2b5c2893817ec858de5c9607b0e0e`
- 병합 결과:
  - CI 빌드 번호 자동 주입/검증이 main에 반영됨.
  - 로컬 Release 빌드 스크립트 `Scripts/build-local.sh`가 main에 반영됨.
  - README 버전 정책과 로컬 빌드 안내가 main에 반영됨.
- 주의:
  - 이번 CI는 GitHub macOS ARM64 runner에서 검증한 결과이며, 사용자 Mac에 앱을 설치하거나 Finder 서비스 라우팅을 확인한 것은 아님.
  - 제품 버전(`MARKETING_VERSION`)은 여전히 의미 기반으로 관리하고, Build 번호만 자동 생성한다.
- 판정: **PR #18 CI PASS / MERGED TO MAIN / LOCAL MAC AND FINDER VALIDATION PENDING**.


### CHECKPOINT-2026-12-01-009 — 자동 빌드 산출물 확인

- 날짜: 2026-12-01 (JST)
- PR #18 CI 산출물 확인:
  - Artifact: `neulbo-media-info-arm64`
  - Artifact ID: `15437214495`
  - 크기: 4,474,899 bytes
  - SHA-256: `fdc57b35d98374964598f72e7f7e8e3e4655b1a4ecde4c303c7832e75a541333`
  - 만료 예정: 2026-12-15 00:20:47 UTC
  - 다운로드/보관 페이지: https://github.com/neulbo00/neulbo-media-info/actions/runs/46544299187
- CI 세부 단계 13개 확인:
  - ARM64 runner 확인, Xcode 프로젝트 생성, 앱 빌드, MediaInfo runtime stage/verify, synthetic WAV 검사, 앱 번들 및 Finder Services plist 검사, 코드 서명/서명 검증, ZIP 업로드 모두 SUCCESS.
- 빌드 번호는 workflow run #187을 앱 번들에 주입하고 plist 검증에서 일치 확인.
- 사용자 Mac에 설치/실행하지 않았으므로 Finder 서비스가 어느 앱 복사본을 선택하는지에 대한 검증은 여전히 남아 있음.
- 판정: **ARM64 CI ARTIFACT AVAILABLE / BUILD 187 VERIFIED / USER MAC INSTALL AND FINDER ROUTING STILL PENDING**.


### CHECKPOINT-2026-12-01-010 — Finder Test 앱의 구버전 출처 정정

- 날짜: 2026-12-01 (JST)
- 사용자 확인: `~/Applications/neulbo MEDIA INFO - Finder Test.app`은 최신 빌드에서 생성한 앱이 아니라 **이전 버전에서 만들어진 테스트 앱**이다.
- 따라서 이 앱을 최신 구현 또는 최신 빌드의 대표 앱으로 취급하지 않는다. 기존 CHECKPOINT-2026-12-01-006의 버전/build 정보가 확인되지 않았다는 관찰은 유지하되, 최신 앱 여부에 관한 불확실성은 사용자 확인으로 해소되었다.
- 현재 최신 CI 기준 산출물은 CHECKPOINT-2026-12-01-009의 Actions #187 Artifact(Build 187)이다. 단, 해당 Artifact를 사용자 Mac에 설치해 검증했다는 뜻은 아니다.
- 남은 작업:
  1. 사용자 Mac에서 실제로 최신 Actions #187 Artifact를 설치/압축 해제한 경로를 확인한다.
  2. 그 앱의 Bundle ID, version/build, `NSPortName`, 실행 파일/CLI 및 서명 정보를 읽기 전용으로 확인한다.
  3. 최신 앱을 정식 기준 앱으로 정한 뒤, 중복 앱 등록을 안전하게 정리할 방안을 결정한다.
  4. Finder에서 앱이 종료된 상태의 cold launch와 반복 호출이 모두 동일한 앱으로 연결되는지 확인한다.
- 조치 제한: 앱 삭제, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 아직 수행하지 않는다.
- 코드 변경: 없음.
- 판정: **FINDER TEST APP CONFIRMED AS LEGACY / LATEST CI ARTIFACT NOT YET INSTALLED OR VERIFIED ON USER MAC / ROUTING ISSUE OPEN**.


### CHECKPOINT-2026-12-01-011 — GitHub Actions Build 187 산출물 직접 검사

- 날짜: 2026-12-01 (JST)
- GitHub Actions Artifact ID `15437214495`를 다운로드해 ZIP 내부를 직접 검사했다.
- 외부 Artifact ZIP:
  - 파일: `neulbo-media-info-build-187.zip`
  - SHA-256: 기존 CHECKPOINT-2026-12-01-009에 기록한 `fdc57b35d98374964598f72e7f7e8e3e4655b1a4ecde4c303c7832e75a541333`와 일치.
  - 내부에 앱 패키지 ZIP `neulbo-media-info-arm64.zip` 포함.
- 내부 앱 패키지 ZIP SHA-256: `cb1b626305005f2d067c535025f4fb62f16d664d18e6e2431c79c1aa535509ff`.
- 앱 번들 Info.plist에서 직접 확인:
  - `CFBundleIdentifier=com.neulbo.media-info`
  - `CFBundleShortVersionString=0.1.0`
  - `CFBundleVersion=187`
  - `CFBundleExecutable=neulbo MEDIA INFO`
  - `LSMinimumSystemVersion=14.0`
  - Finder service: `NSMessage=analyzeService`, `NSPortName=neulbo MEDIA INFO`, 메뉴명 `미디어 정보 보기`, `NSRequiredContext={}`.
  - `NSSendFileTypes`: public.movie, public.video, public.audio, public.image, public.subtitle.
- `file` 검사로 앱 실행 파일, MediaInfo CLI, libmediainfo 및 libzen이 모두 Mach-O ARM64임을 확인했다.
- CI Run #187에서 코드 서명 및 서명 검증 단계가 SUCCESS였다는 기존 기록은 유지한다. 이번 컨테이너 검사에서는 macOS `codesign` 명령으로 서명을 재검증하지 않았다.
- 중요한 한계:
  - Build 187 아카이브의 구조, plist 메타데이터, Mach-O 아키텍처 확인은 완료.
  - 사용자 Mac에 설치/실행/등록하지 않았으므로 Launch Services가 이 앱을 선택하는지, Finder 콜드 런치 및 반복 호출이 정상인지 미검증.
  - 동일 Bundle ID/NSPortName을 가진 구버전 앱 복사본 및 과거 등록 흔적은 아직 정리하지 않았다.
- 다음 단계:
  1. 사용자가 Build 187 앱을 `~/Applications/neulbo MEDIA INFO.app`의 단일 기준 경로에 배치한다.
  2. 사용자 Mac에서 해당 앱의 실제 경로, version/build, Bundle ID, service port, 실행 중 프로세스 경로를 읽기 전용으로 확인한다.
  3. Launch Services 중복 등록 정리 계획을 수립하되, 사용자 동의 전 앱 삭제/휴지통 비우기/DB 초기화는 하지 않는다.
  4. Finder 앱 종료 상태 cold launch 및 반복 호출 테스트를 수행한다.
- 판정: **BUILD 187 ARTIFACT DOWNLOADED AND BUNDLE METADATA/ARM64 VERIFIED / USER MAC INSTALL AND FINDER ROUTING PENDING**.


### CHECKPOINT-2026-12-01-012 — Build 187 다운로드 앱 설치 보고 및 실제 번들 확인 대기

- 날짜: 2026-12-01 (JST)
- 사용자 보고: Build 187 앱을 Downloads에 설치/압축 해제했으며, Finder에 표시되는 앱 이름은 **`늘보 미디어 인포 3`**로 설정되어 있음.
- 아직 확인되지 않은 사항:
  - 정확한 전체 경로 및 실제 번들 파일명(`.app` 확장자 포함 여부)
  - 앱 번들의 `CFBundleIdentifier`, `CFBundleShortVersionString`, `CFBundleVersion`, `NSPortName`
  - 이름이 바뀐 것이 단순 Finder 표시명 변경인지, 다른 앱 복사본인지 여부
  - 해당 앱이 실제로 Build 187인지, Finder Services에 등록/선택되는지 여부
- Build 187의 기준 정보는 CHECKPOINT-2026-12-01-011을 유지한다. 이름만으로 최신 빌드라고 판정하지 않는다.
- 조치 원칙:
  1. 현재 Downloads 앱을 삭제하거나 이름을 다시 바꾸지 않는다.
  2. 앱 번들의 실제 메타데이터를 읽기 전용으로 확인한다.
  3. Build 187 및 Bundle ID/service port가 일치하면 이후 정식 설치 경로를 정하고 Launch Services 중복 등록을 조사한다.
- 코드 변경: 없음.
- 판정: **USER REPORTS DOWNLOAD/EXTRACTION COMPLETE / APP NAME REPORTED AS `늘보 미디어 인포 3` / BUNDLE IDENTITY AND BUILD 187 NOT YET VERIFIED**.


### CHECKPOINT-2026-12-01-013 — 사용자 Mac에서 Build 187 확인

- 날짜: 2026-12-01 (JST)
- 사용자 확인: Downloads의 **`늘보 미디어 인포 3`** 앱 정보에서 Build 번호 **187** 확인.
- 따라서 이 앱은 최신 GitHub Actions Build 187 테스트 산출물로 식별되었다.
- 테스트 기준 앱 이름/위치:
  - 표시명: `늘보 미디어 인포 3`
  - 위치: Downloads (사용자 보고)
  - Bundle ID / 서비스 포트는 Build 187 산출물 기준 `com.neulbo.media-info` / `neulbo MEDIA INFO`; 사용자 Mac 설치본에서의 직접 재확인은 아직 미실시.
- 다음 단계:
  1. 이 앱을 실행하거나 Finder에서 선택한 미디어 파일에 대해 **미디어 정보 보기**를 호출한다.
  2. 앱이 종료된 상태의 첫 호출(cold launch)에서 Build 187이 실행되는지 확인한다.
  3. 정보창을 닫은 뒤 다시 호출해도 같은 Build 187 앱이 열리는지 확인한다.
  4. 이후 앱 실행 중 호출과 복수 파일 선택을 별도로 검사한다.
- 아직 수행하지 않은 작업: 구버전 앱 삭제/이동, Launch Services DB 초기화, 강제 재등록.
- 판정: **BUILD 187 CONFIRMED BY USER ON MAC / FINDER SERVICE ROUTING TEST PENDING**.


### CHECKPOINT-2026-12-01-014 — Finder 서비스가 Build 1 앱으로 연결되는 현상 재현

- 날짜: 2026-12-01 (JST)
- 사용자 테스트 보고: Build 187 앱을 기준으로 Finder에서 앱이 종료된 상태의 **미디어 정보 보기** 서비스를 호출했으나, 연결되어 열린 앱의 빌드 번호가 **1**로 표시됨.
- 판정:
  - Build 187 설치 자체는 사용자 확인 완료(CHECKPOINT-013).
  - Finder 서비스 호출은 여전히 Build 1 앱으로 연결되는 것으로 사용자 관찰됨.
  - 따라서 Finder 서비스 제공자 선택/Launch Services 중복 등록 문제는 해결되지 않음.
  - Build 1 앱의 실제 실행 경로 및 번들 정체는 아직 미확인. 사용자가 본 Build 1 표시가 어느 앱 복사본에서 나온 것인지 확인해야 함.
- 다음 진단:
  1. Finder 서비스로 정보창을 연 상태를 유지한다.
  2. 실행 중인 `neulbo MEDIA INFO` 프로세스의 PID 및 실제 실행 파일 경로를 읽기 전용으로 수집한다.
  3. 해당 경로의 Info.plist에서 Bundle ID, version/build, NSPortName을 확인한다.
  4. 실제 선택된 앱 경로를 확정한 뒤 Launch Services 등록 정리 방안을 결정한다.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 아직 수행하지 않는다.
- 코드 변경: 없음.
- 판정: **FINDER SERVICE STILL ROUTES TO BUILD 1 / SELECTED APP PATH NOT YET IDENTIFIED / READ-ONLY PROCESS PATH DIAGNOSTIC REQUIRED**.


### CHECKPOINT-2026-12-01-015 — Finder 서비스 실행 프로세스 검색 결과

- 날짜: 2026-12-01 (JST)
- Build 1 정보창이 표시된 상태에서 사용자가 실행한 읽기 전용 명령:
  `pgrep -fl 'neulbo|MediaInfo'`
- 결과:
  - 출력된 일치 항목은 Chrome crash handler, Gemini crash handler, Google Drive crash handler, Stats 업데이트 프로세스뿐.
  - `neulbo` 또는 `MediaInfo`가 포함된 앱 본체 프로세스는 결과에서 확인되지 않음.
  - 앞선 `pgrep -x "neulbo MEDIA INFO"` 역시 출력이 비어 있었음.
- 판정:
  - 현재 확보한 프로세스 검색 결과만으로는 Finder 서비스가 실행한 앱의 PID/실행 경로를 식별할 수 없음.
  - 프로세스 이름이 예상과 다르거나, 명령 실행 시점에 정보창/앱이 이미 닫혔거나, 서비스 실행 방식이 예상과 다를 가능성이 남아 있음. 어느 경우인지는 미확정.
  - Build 1이 실제로 어느 앱 복사본에서 실행됐는지 아직 특정하지 못함.
- 다음 단계:
  1. 사용자가 명령 실행 시점에 Build 1 정보창이 실제로 열려 있었는지 확인.
  2. 열려 있었다면 Activity Monitor에서 해당 창/프로세스를 확인하거나 macOS 애플리케이션 프로세스 목록을 이용해 실제 프로세스 이름을 찾는다.
  3. PID가 확인되면 실행 파일 경로 및 해당 번들의 Build/Bundle ID/NSPortName을 읽기 전용으로 검사한다.
- 안전 제한: 앱 복사본 삭제, 휴지통 비우기, Launch Services DB 초기화, 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **PROCESS SEARCH DID NOT IDENTIFY THE APP / BUILD 1 PROVIDER PATH STILL UNKNOWN / CONFIRM WINDOW STATE BEFORE NEXT DIAGNOSTIC**.


### CHECKPOINT-2026-12-01-016 — Build 1 정보창은 열렸으나 다른 앱 창 뒤에 표시됨

- 날짜: 2026-12-01 (JST)
- 사용자 추가 확인:
  - 앞선 프로세스 검색 명령 실행 당시 미디어 정보창은 실제로 열려 있었음.
  - 해당 정보창은 다른 프로그램 창 뒤편에 가려져 있었음.
- 진단상 의미:
  - Finder 서비스 호출로 정보창이 생성되었다는 점은 확인됨.
  - 그러나 창이 전면으로 올라오지 않는 문제는 사용자 Mac의 Finder 콜드 런치 상황에서도 재현됨.
  - 기존 PR #16의 foreground ordering 변경이 이 실제 상황을 해결하지 못했거나, Launch Services/서비스 호출 시점의 활성화 제약과 상호작용할 가능성이 있음. 구체 원인은 미확정.
  - `pgrep -fl 'neulbo|MediaInfo'` 출력에 앱 본체가 없었던 것은, 정보창이 뒤에 열린 상태였다는 사실과 함께 재검토해야 함. 실행 프로세스 이름이 검색 패턴과 다를 가능성은 남아 있음.
- 이슈 분리:
  1. **서비스 제공자 라우팅:** Build 187 설치가 확인됐지만 Finder 호출 시 Build 1이 표시됨. 실제 선택된 앱 경로는 여전히 미확인.
  2. **창 전면 표시:** 정보창은 생성되나 다른 앱 창 뒤에 가려짐. 사용자 Mac에서 재현 확인.
- 다음 단계:
  1. 정보창을 다시 열어 둔 상태에서 Activity Monitor의 프로세스 목록을 확인하고, 앱 이름/프로세스를 찾아 PID와 실제 경로를 식별한다.
  2. 실행 경로가 확인되면 해당 앱 번들의 Build/Bundle ID/NSPortName을 읽기 전용으로 확인한다.
  3. 라우팅 문제를 특정한 뒤, 전면 표시 문제는 Finder 서비스 콜드 런치/기존 앱 실행 상태를 나눠 별도 재현하고 코드와 호출 흐름을 재검토한다.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **INFO WINDOW CREATION CONFIRMED / WINDOW REMAINS BEHIND OTHER APP / BUILD 1 PROVIDER PATH UNKNOWN / ROUTING AND FOREGROUND ISSUES TRACKED SEPARATELY**.


### CHECKPOINT-2026-12-01-017 — Activity Monitor에서 Build 1 프로세스 PID 확인

- 날짜: 2026-12-01 (JST)
- 사용자가 Build 1 정보창이 열린 상태에서 Activity Monitor 스크린샷 제공.
- 스크린샷에서 확인되는 항목:
  - 프로세스 이름: `neulbo MEDIA INFO`
  - PID: `29734`
  - 사용자: `neulbo`
  - 디스크 탭에서 읽은 바이트 537 KB, 쓴 바이트 0바이트로 표시.
  - 사용자는 해당 프로세스가 Build 1이라고 확인.
- 정정:
  - 직전 CHECKPOINT-016의 `pgrep` 검색 결과는 앱 프로세스가 없다는 의미가 아니며, 실제 앱이 실행 중인 상태에서도 검색 명령으로 식별되지 않았음.
  - Activity Monitor가 실제 프로세스와 PID를 확인해 주었으므로, 다음 진단은 프로세스 이름 검색이 아니라 PID `29734`를 직접 대상으로 한다.
- 다음 단계: 정보창을 열린 상태로 유지하고 `lsof -a -p 29734 -d txt -Fn` 등으로 실제 실행 파일 경로를 읽기 전용 확인한다. 이후 해당 앱 번들의 Build/Bundle ID/NSPortName을 확인한다.
- 안전 제한: 앱 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **BUILD 1 PROCESS CONFIRMED IN ACTIVITY MONITOR / PID 29734 / EXECUTABLE PATH STILL TO BE IDENTIFIED**.


### CHECKPOINT-2026-12-01-018 — PID 29775 실행 경로 조회 결과 없음

- 날짜: 2026-12-01 (JST)
- 사용자가 PID `29775`에 대해 아래 읽기 전용 명령을 실행했으나 출력이 비어 있었음:
  `lsof -a -p 29775 -d txt -Fn 2>/dev/null | head -20`
- 판정: PID 29775의 실행 파일 경로는 확인되지 않음. 이 결과만으로 PID가 종료됐는지, 번호가 잘못됐는지, 프로세스 접근이 제한됐는지는 구분할 수 없음.
- 앞선 PID 29734의 결과는 별도로 유효하며, 실행 파일 경로가 macOS AppTranslocation 임시 경로 아래의 `neulbo MEDIA INFO.app/Contents/MacOS/neulbo MEDIA INFO`였음.
- 다음 단계: Activity Monitor에서 현재 실행 중인 `neulbo MEDIA INFO`의 PID를 다시 확인하고, 해당 PID가 살아 있는지 `ps -p <PID> -o pid=,comm=`로 확인한 직후 같은 PID로 `lsof`를 실행한다. PID 29734의 경로는 필요하면 앱 번들 메타데이터 조사에 사용한다.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **PID 29775 PATH NOT RETURNED / PID 29734 TRANLOCATION PATH CONFIRMED / CURRENT PID NEEDS IMMEDIATE VALIDATION**.


### CHECKPOINT-2026-12-01-019 — PID 29775 프로세스 생존 확인 결과 없음

- 날짜: 2026-12-01 (JST)
- 사용자가 `ps -p 29775 -o pid=,comm=` 실행. 출력이 비어 있었음.
- 판정: 조회 시점에 PID 29775 프로세스는 확인되지 않음. 이 PID는 현재 유효한 앱 프로세스 PID가 아니므로 이 번호로 추가 `lsof`를 반복하지 않는다.
- 사용자가 앱을 미리 실행할 필요는 없음. 목표는 앱이 종료된 상태에서 Finder 서비스를 호출해 앱/정보창이 자동으로 생성되는 것임.
- 유효한 기존 증거: PID 29734의 `lsof` 출력에서 실행 경로가 AppTranslocation 아래의 `neulbo MEDIA INFO.app`로 확인됨. 이 경로가 현재도 존재하는지 확인한 뒤 Info.plist의 Bundle ID/version/build/service port를 읽기 전용으로 조사한다.
- 다음 단계: PID 29734에서 확보한 정확한 AppTranslocation 앱 경로를 대상으로 번들 디렉터리 존재 여부와 Info.plist 메타데이터를 읽기 전용 조회한다. 경로가 사라졌다면 Finder 서비스 재호출 후 Activity Monitor에서 그 순간의 PID를 다시 확인한다.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **PID 29775 NOT PRESENT AT CHECK TIME / NO PRE-LAUNCH REQUIRED / PID 29734 TRANLOCATION PATH REMAINS THE BEST TRACE**.


### CHECKPOINT-2026-12-01-020 — AppTranslocation 임시 경로 소멸 확인

- 날짜: 2026-12-01 (JST)
- 사용자가 PID 29734에서 과거 확인한 AppTranslocation 앱 경로를 대상으로 디렉터리 존재 여부 및 Info.plist 조회를 실행.
- 결과: `AppTranslocation 경로가 더 이상 존재하지 않습니다.`
- 판정:
  - 해당 경로는 macOS AppTranslocation의 임시 실행 위치이며, 현재는 마운트/경로가 유지되지 않음.
  - 과거 PID 29734가 해당 임시 경로에서 실행됐다는 증거는 유효하지만, 지금 그 경로에서 번들 메타데이터를 읽을 수는 없음.
  - PID 29775는 별도 `ps` 확인에서 존재하지 않았음.
  - 앱을 수동으로 미리 실행하지 않는다는 테스트 원칙을 유지한다.
- 다음 단계:
  1. Finder에서 앱이 종료된 상태로 미디어 파일 우클릭 → **미디어 정보 보기**를 다시 호출한다.
  2. 정보창이 열리면 Activity Monitor에서 `neulbo MEDIA INFO` 프로세스를 즉시 찾아 현재 PID를 확인한다.
  3. 그 현재 PID에 대해 즉시 `lsof -a -p <현재PID> -d txt -Fn 2>/dev/null | head -20`을 실행해 실행 경로를 수집한다.
  4. 경로가 확보되면 즉시 같은 세션에서 Info.plist의 Bundle ID/version/build를 읽는다. AppTranslocation 경로는 서비스 종료/재호출 후 사라질 수 있으므로 지체하지 않는다.
- 안전 제한: 앱 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **OLD APPTRANSLOCATION PATH EXPIRED / HISTORICAL PID 29734 PATH EVIDENCE RETAINED / NEED FRESH PID AND PATH DURING FINDER SERVICE SESSION**.


### CHECKPOINT-2026-12-01-021 — 다음 진단 절차를 실시간 PID 캡처로 전환

- 날짜: 2026-12-01 (JST)
- 기존 PID 29734는 AppTranslocation 임시 경로를 보여준 과거 증거이며, 경로가 사라져 현재 메타데이터를 조회할 수 없음.
- PID 29775는 `ps` 조회에서 존재하지 않아 현재 진단 대상으로 사용하지 않음.
- 다음 절차는 앱을 미리 실행하지 않고, 앱 종료 상태에서 Finder 서비스를 호출한 뒤 정보창이 열린 동안 Activity Monitor에서 **그 순간의 현재 PID**를 확인해 즉시 `ps`와 `lsof`로 경로를 수집하는 방식으로 진행한다.
- PID를 재사용하거나 이전 PID를 추측하지 않는다.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 코드 변경: 없음.
- 판정: **STALE PID DIAGNOSTICS DISCARDED / LIVE FINDER-SERVICE PID CAPTURE REQUIRED**.


### CHECKPOINT-2026-12-01-022 — Activity Monitor에서 새 Finder 서비스 프로세스 PID 재확인

- 날짜: 2026-12-01 (JST)
- 사용자가 Finder 서비스로 정보창을 연 상태에서 Activity Monitor 스크린샷 제공.
- 화면에서 확인되는 항목:
  - 프로세스 이름: `neulbo MEDIA INFO`
  - 현재 PID: `29942`
  - 사용자: `neulbo`
  - Activity Monitor는 `모든 프로세스` 보기이며 디스크 탭이 표시됨.
- 이전 PID `29775`는 터미널 `ps` 조회 시점에 존재하지 않았고, 이번 스크린샷의 PID는 `29942`로 달라졌다. 따라서 이전 PID를 재사용하지 않는다.
- 현재 화면은 프로세스 존재를 확인하지만 실행 파일의 전체 경로, 앱 번들 경로 및 Build 번호는 보여주지 않는다.
- 다음 단계: Activity Monitor에서 해당 프로세스 행을 더블클릭해 프로세스 정보 창을 열고, 실행 파일 경로를 확인할 수 있는 세부 정보를 확보한다. 경로를 확인한 뒤 해당 앱의 Info.plist에서 Bundle ID/version/build/NSPortName을 읽기 전용으로 확인한다.
- 코드 변경: 없음. 앱 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록도 수행하지 않음.
- 판정: **LIVE PROCESS PID 29942 CONFIRMED / EXECUTABLE AND APP BUNDLE PATH STILL UNKNOWN / PROCESS INFO DETAILS REQUIRED**.


### CHECKPOINT-2026-12-01-023 — Activity Monitor에서 Finder 서비스 앱의 실제 실행 경로 확인

- 날짜: 2026-12-01 (JST)
- 사용자가 Activity Monitor의 프로세스 정보에서 복사한 열린 파일 경로:
  `/private/var/folders/cn/6_09sp216cz0428t4cn8sqsw0000gn/T/AppTranslocation/5C05F3BD-412E-475F-912C-539C4EC59CF6/d/neulbo MEDIA INFO.app/Contents/MacOS/neulbo MEDIA INFO`
- 판정:
  - Finder 서비스로 실행된 앱 본체의 경로가 macOS AppTranslocation 임시 위치임을 확인.
  - 이는 Downloads의 Build 187 앱 경로가 아니라 AppTranslocation 아래의 앱 복사본에서 실행됐음을 보여준다.
  - 다만 이 경로의 앱 번들 버전/빌드 번호는 아직 확인하지 않았으므로 Build 1인지 여부는 이 경로만으로 단정하지 않는다.
  - AppTranslocation 경로는 프로세스 종료 후 사라질 수 있으므로, 실행 중인 동안 해당 앱의 Info.plist를 즉시 읽어 Bundle ID, short version, build number, Finder service metadata를 확인한다.
- 다음 단계: 앱 프로세스가 살아 있는 동안 아래 경로의 `Contents/Info.plist`에서 메타데이터를 읽기 전용으로 확인한다. 이후 실제 Launch Services 등록 및 배포 앱의 격리(quarantine) 상태를 별도 검토하되, 삭제/초기화는 하지 않는다.
- 코드 변경: 없음.
- 안전 제한: 앱 복사본 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 수행하지 않음.
- 판정: **FINDER SERVICE EXECUTABLE PATH CONFIRMED UNDER APPTRANSLOCATION / BUNDLE BUILD NUMBER STILL TO BE VERIFIED**.


### CHECKPOINT-2026-12-01-024 — Finder 서비스가 실행한 구버전 빌드 확인

- 날짜: 2026-12-01 (JST)
- 사용자가 AppTranslocation 경로의 앱 번들에서 직접 읽은 `Contents/Info.plist` 결과:
  - `CFBundleShortVersionString = 0.1.0`
  - `CFBundleVersion = 1`
  - `CFBundleIdentifier = com.neulbo.media-info`
  - Finder 서비스 메시지: `analyzeService`
  - 서비스 포트: `neulbo MEDIA INFO`
  - 메뉴명: `미디어 정보 보기`
  - 지원 유형: movie, video, audio, image, subtitle
- 판정:
  - Finder 서비스 호출이 실제로 Build 1 앱 복사본을 실행했다는 사실을 확인.
  - 해당 실행 파일은 AppTranslocation 임시 경로 아래에 있음.
  - Build 187 설치본 자체의 버전 설정 문제라기보다, macOS가 동일 Bundle ID / 서비스 포트의 구버전 앱 복사본을 서비스 제공자로 선택하는 등록/발견 문제로 범위를 좁힘.
  - AppTranslocation은 macOS Gatekeeper의 앱 격리 실행 경로와 관련되지만, 현재 자료만으로 원본 앱의 정확한 위치나 격리 속성, Launch Services가 선택한 등록 항목의 출처까지 확정하지 않음.
- 다음 단계:
  1. 실행 중인 앱의 AppTranslocation 경로에서 원본 앱 위치를 역추적할 수 있는지, 그리고 기존 앱 복사본의 위치/격리 속성을 읽기 전용으로 조사.
  2. Downloads에 둔 Build 187 설치본과 과거 앱 복사본의 Launch Services 서비스 등록 상태를 비교.
  3. 원인과 안전한 수정 절차를 확정하기 전까지 앱 삭제/이동, 휴지통 비우기, Launch Services DB 초기화 및 강제 재등록은 하지 않음.
- 코드 변경: 없음.
- 판정: **FINDER SERVICE CONFIRMED RUNNING BUILD 1 FROM APPTRANSLOCATION**.


### CHECKPOINT-2026-12-01-025 — 구버전 앱 제거 후 최신 앱으로 Finder 서비스 정상 실행

- 날짜: 2026-12-01 (JST)
- 사용자 확인: 이전 버전 앱을 삭제한 뒤 Finder 우클릭 서비스 실행 시 최신 프로그램으로 열림.
- 판정:
  - 동일한 Bundle ID(`com.neulbo.media-info`)와 Finder 서비스 포트(`neulbo MEDIA INFO`)를 가진 구버전 앱 복사본이 최신 앱보다 우선 선택되던 문제가, 구버전 앱 제거 후 해소된 것으로 사용자 테스트에서 확인됨.
  - Build 1의 AppTranslocation 실행 경로 및 Build 1 메타데이터 확인에 이어, 실제 사용자 동작으로 최신 앱 실행을 검증함.
  - 최신 앱의 정확한 빌드 번호가 이번 Finder 실행에서 다시 확인된 것은 아니므로, 최신 앱으로 연결된 사실과 Build 187 실행 확인은 구분해서 기록.
- 변경 사항: 사용자가 직접 이전 버전 앱을 삭제함. assistant는 삭제 작업을 수행하지 않음.
- 코드 변경: 없음.
- 다음 단계: Finder 우클릭으로 정보창 표시, 전면 표시, 미디어 메타데이터 정확성, 지원 파일 형식별 동작을 실제 파일로 테스트. 이상이 없으면 현재 해결 상태를 기준으로 작업 일지 및 README의 설치/업데이트 안내를 보완할지 검토.
- 판정: **FINDER SERVICE NOW OPENS THE CURRENT APP AFTER OLD APP REMOVAL (USER-VERIFIED)**.


### CHECKPOINT-2026-12-02-026 — 미디어 메타데이터 표시값에 단위 추가

- 날짜: 2026-12-02 (JST)
- 사용자 요청: 정보창에서 파일 용량과 비트레이트가 숫자로만 표시되어 의미를 파악하기 어렵기 때문에 단위를 붙이고, 다른 항목도 필요한 경우 단위를 함께 표시.
- 기준 코드 확인:
  - 화면의 필드 행은 `MediaField.value`를 표시.
  - MediaInfo JSON 원본 값은 `MediaField.rawValue`에 별도로 보존.
  - 따라서 원본/RAW JSON을 바꾸지 않고 화면 표시값만 포맷하는 방식으로 구현.
- 작업 브랜치: `feature/metadata-display-units`
- 변경 파일: `Sources/NeulboMediaInfo/MediaModels.swift`
- 표시 규칙:
  - 파일/스트림 용량: ByteCountFormatter 기반 파일 크기 단위(B, KB, MB, GB 등)
  - 비트레이트/전체 비트레이트 및 nominal/minimum/maximum bitrate: bit/s, kb/s, Mb/s, Gb/s
  - 재생 시간(Duration): MediaInfo 원본 밀리초를 초/분/시간 단위로 표시
  - Delay 계열: ms
  - Sampling rate: Hz 또는 kHz
  - Frame rate 계열: fps
  - 영상 크기(Width/Height 및 stored/sampled dimensions): px
  - Bit depth: bit
  - Frame count: frames
  - Audio channels: ch
  - Samples per frame: samples
  - Rotation: °
  - MaxCLL/MaxFALL: cd/m²
- 보존 원칙:
  - `rawValue` 및 Raw MediaInfo JSON은 변경하지 않음.
  - 숫자 값으로 안전하게 해석 가능한 필드에만 단위를 붙임. 문자열/복합값/미등록 필드는 기존 원문 그대로 표시.
  - AVFoundation fallback 필드처럼 이미 사람이 읽을 수 있는 문자열인 값도 숫자 파싱에 실패하면 그대로 표시.
- 검증 상태:
  - 소스 변경 및 GitHub 브랜치 반영 완료.
  - 아직 macOS Xcode 빌드/CI 결과 및 실제 Finder 정보창에서의 표시 검증 전.
  - 다음 단계: PR 생성 후 GitHub Actions 빌드 통과 확인. 이후 사용자의 Mac에서 Build artifact를 설치해 MXF/MOV/MP4/WAV 등 실제 파일의 값과 단위가 맞는지 확인.
- 코드 변경: 있음. UI 레이아웃은 변경하지 않고 모델의 표시값 포맷터만 추가.
- 판정: **DISPLAY-ONLY UNIT FORMATTING IMPLEMENTED / RAW METADATA PRESERVED / BUILD AND REAL-FILE VALIDATION PENDING**.


### CHECKPOINT-2026-12-02-027 — 표시 단위 CI 통과 및 PR #19 병합

- 날짜: 2026-12-02 (JST)
- PR: [#19 Add units to displayed media metadata values](https://github.com/neulbo00/neulbo-media-info/pull/19)
- 병합: **완료**, squash merge
- 병합 커밋: `dcbcd87537ebb86202c1154a901d50c4c6fa4c1d`
- CI:
  - Actions run ID: `46802854356`, run number `207`
  - build job: **completed / success**
  - ARM64 app artifact: `neulbo-media-info-arm64`
  - Artifact ID: `15567032320`
  - Artifact SHA-256: `60000f4f5a94c113e0b03e3620188c54fe5ddaadca1f35fb442d96fcb7fa8fc3`
  - [Actions run](https://github.com/neulbo00/neulbo-media-info/actions/runs/46802854356)
  - Artifact 만료: 2026-12-16 03:30 UTC
- 변경 파일: `Sources/NeulboMediaInfo/MediaModels.swift`, `docs/WORK_LOG.md`
- 구현: MediaField 표시값에 파일 크기, 비트레이트, 재생 시간, 지연, 샘플링 주파수, 프레임레이트, 픽셀 크기, 비트 심도, 프레임 수, 채널 수 등의 단위를 적용. 원본 typed value와 RAW MediaInfo JSON은 그대로 보존.
- 테스트 기준 자료: 사용자가 제공한 MediaInfoLib 26.10 JSON.
  - 대상은 MXF가 아니라 MOV 컨테이너의 ProRes 422 LT 파일임.
  - General: FileSize 28,961,081,344 bytes, OverallBitRate 101,452,524 bit/s, Duration 2,283.715 ms 단위의 MediaInfo 시간값(실제 재생 시간 2,283.715초), FrameRate 29.970.
  - Video: ProRes 422 LT, 1920×1080, 99,142,860 bit/s, Interlaced / TFF, 4:2:2.
  - Audio: PCM, 24-bit, 48,000 Hz, 2 channels.
  - 별도 QuickTime timecode track 존재.
- 사용자 피드백: 정보창 표시값이 통과한 것으로 보인다고 보고. 이 피드백은 긍정적인 예비 확인으로 기록하며, 구체적인 화면 캡처/앱 빌드 번호/실제 Finder 경로가 함께 확인된 완전한 재현 검증으로 확대 해석하지 않음.
- 검증 구분:
  - 코드 및 ARM64 CI 빌드: **PASS**
  - PR 병합: **완료**
  - 제공 JSON의 메타데이터 기준값 확인: **PASS**
  - 병합 후 새 main Artifact를 사용자 Mac에 설치한 Finder 실파일 테스트: **별도 확인 필요**
- 다음 단계:
  1. 최신 main의 후속 CI/Artifact 상태를 확인하고, 사용자가 실제 Finder 우클릭으로 ProRes MOV를 열어 표시값과 RAW JSON이 일치하는지 확인.
  2. 동일한 표시 포맷을 MXF, MP4, WAV 등에서 점검. MXF는 실제 MXF fixture로 별도 검증.
  3. FileSize / StreamSize 표시가 실제 UI의 요약 영역과 트랙 상세 영역 어디에 노출되는지 확인. 현재 PR은 MediaField.value 경로를 포맷하며, 별도 요약용 MediaInspection.fileSize 연결 여부와는 구분.
- 판정: **PR #19 MERGED / ARM64 CI PASS / USER REPORTS DISPLAY VALUES APPEAR TO PASS / POST-MERGE FINDER VALIDATION STILL REQUIRED**.


### CHECKPOINT-2026-12-02-028 — MediaInfo 26.10 실제 키 이름에 맞춘 필드 그룹 매핑 보완

- 날짜: 2026-12-02 (JST)
- 근거: 사용자가 제공한 MediaInfoLib 26.10 ProRes 422 LT MOV JSON과 `docs/METADATA_REPORT_REAUDIT.md`의 기존 키 불일치 감사.
- 작업 브랜치: `fix/mediainfo-field-aliases`
- 변경 파일: `Sources/NeulboMediaInfo/MediaInfoCLIInspector.swift`
- 수정 내용:
  - `Format_Commercial` / `Format_Commercial_IfAny`를 기존 codec/commercial-name 그룹에 연결.
  - `TimeCode_FirstFrame` / `TimeCode_LastFrame` 실제 키 이름을 timecode 필드 그룹과 라벨에 연결.
  - Other 타입의 timecode 트랙에 Timecode / Track identity / Timing 그룹 추가. DropFrame, Stripped, FrameRate, FrameCount도 해당 그룹에서 확인 가능하게 구성.
  - General 그룹에 `OverallBitRate_Mode`, `Encoded_Application`, `Encoded_Library` 실제 키를 우선 표시 대상으로 추가.
  - Video / Audio의 commercial format 및 encoded application alias를 보완.
  - Text / Image에도 commercial format alias를 적용.
- 테스트 기준 샘플에서 실제 확인된 키:
  - General: `Format_Commercial`, `OverallBitRate_Mode`, `Encoded_Library`
  - Video: `Format_Commercial`, `TimeCode` 관련 별도 Other 트랙
  - Other: `TimeCode_FirstFrame`, `TimeCode_LastFrame`, `TimeCode_DropFrame`, `TimeCode_Stripped`
- 보존 원칙: 필드 원본 key/value는 변경하지 않으며, priority/group/label 메타데이터만 보완. 매핑되지 않는 값은 계속 Additional information에 남김.
- 검증 상태:
  - PR #20 ARM64 GitHub Actions build: **PASS** (run #210, run ID `46803738433`).
  - Build ARM64 app, bundled MediaInfo runtime, synthetic WAV exercise, app bundle / Finder Services registration, code signing, artifact upload 단계 모두 성공.
  - PR #20 squash merge 완료: `0d1843be261e534e486941b0cd8ca1a33df30e3d`.
  - ARM64 artifact: `neulbo-media-info-arm64`, artifact ID `15567906485`, SHA-256 `11b63bf32ad6aa7d6ce5313198083a8b89ca8bf85c80e9b72908ead781a2165e`, 만료 2026-12-16 03:37 UTC.
  - [PR #20](https://github.com/neulbo00/neulbo-media-info/pull/20) / [Actions run #210](https://github.com/neulbo00/neulbo-media-info/actions/runs/46803738433).
  - 실제 제공 JSON을 코드에 자동 투입하는 fixture regression 테스트는 아직 없으므로, CI PASS는 컴파일/패키징/일반 MediaInfo 런타임 확인을 뜻하며 해당 ProRes JSON의 화면 분류 결과까지 자동 검증한 것은 아님.
- 다음 단계: 병합 후 main의 신규 CI Artifact 생성 확인. 실제 ProRes 422 LT MOV와 MXF를 Finder 우클릭으로 열어 General / Video / Audio / Other 필드 그룹 및 표시값을 실기기에서 검증. 이어 overview-first UI 설계 및 `MediaInspection.fileSize` 표시 연결을 별도 단계로 진행.
- 판정: **PR #20 MERGED / ARM64 CI PASS / SUPPLIED JSON FIELD ALIASES IMPLEMENTED / ACTUAL FIXTURE UI REGRESSION AND POST-MERGE FINDER TEST PENDING**.

### CHECKPOINT-2026-12-02-029 — PR #20 병합 후 main Build #211 성공 및 최신 Artifact 확보

- 날짜: 2026-12-02 (JST)
- 기준 커밋: `0d1843be261e534e486941b0cd8ca1a33df30e3d` (PR #20 squash merge)
- GitHub Actions main run:
  - Run number: **#211**
  - Run ID: `46805527787`
  - 결과: **completed / success**
  - [Actions run #211](https://github.com/neulbo00/neulbo-media-info/actions/runs/46805527787)
- 완료된 모든 단계:
  - Apple Silicon runner 확인
  - 빌드 도구 및 MediaInfo 런타임 설치
  - 앱 아이콘 asset catalog 및 Xcode project 생성
  - ARM64 앱 빌드
  - 독립 실행형 MediaInfo 런타임 stage 및 검증
  - synthetic WAV로 번들 MediaInfo 실행 확인
  - 앱 번들 및 Finder Services 등록 확인
  - 앱 코드 서명 및 검증
  - ARM64 앱 Artifact 업로드
- 최신 Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15568022786`
  - 크기: 4,479,232 bytes
  - SHA-256: `30d7db4b6067640e8e75963ff1a0859002d4f4b81f52e5c85954a76d894a642d`
  - 생성: 2026-12-02 03:52:20 UTC
  - 만료: 2026-12-16 03:52:18 UTC
- 판정:
  - PR #20 병합 코드 기준 main ARM64 CI: **PASS**
  - 앱 패키징 / MediaInfo 런타임 / Finder Services 선언 / 코드 서명 / Artifact 생성: **PASS**
  - 이는 CI 환경에서의 패키징 및 기본 런타임 검증이며, 사용자의 Mac에서 이 Artifact를 설치한 뒤 실제 Finder 우클릭으로 ProRes/MXF 파일을 검사한 결과와는 구분한다.
- 다음 단계:
  1. 사용자가 최신 main Artifact를 설치하고 앱이 종료된 상태에서 Finder 우클릭 → **미디어 정보 보기**를 실행.
  2. ProRes 422 LT MOV에서 General / Video / Audio / Other(Timecode) 분류와 단위 표시 확인.
  3. MXF 실파일에서 트랙별 정보 확인.
  4. UI 점검과 별도로 요약 영역의 파일 크기 표시 및 overview-first 정보 계층을 개선.
- 판정: **MAIN BUILD #211 PASS / LATEST ARM64 ARTIFACT AVAILABLE / REAL-MAC FINDER FIXTURE TEST STILL REQUIRED**.

### CHECKPOINT-2026-12-02-030 — 첫 화면을 파일 개요 중심으로 재구성

- 날짜: 2026-12-02 (JST)
- 근거 문서: `docs/METADATA_REPORT_REAUDIT.md`의 overview-first 권고 및 미사용 `MediaInspection.fileSize` 확인.
- 작업 브랜치: `feature/overview-first-report`
- 변경 파일: `Sources/NeulboMediaInfo/ContentView.swift`
- 변경 내용:
  - 기존 첫 화면의 `ENGINE` / 전체 `TRACKS` 진단 카드 대신 `FILE OVERVIEW` 영역을 배치.
  - 파일 크기: 파일 URL에서 읽은 실제 파일 크기(`MediaInspection.fileSize`)를 우선 표시하고, 없을 때 MediaInfo General의 FileSize로 fallback.
  - 컨테이너: General의 `Format_Commercial_IfAny`, `Format_Commercial`, `Format` 순서로 실제 존재하는 값 표시.
  - 재생 시간 및 전체 비트레이트: General 트랙의 MediaInfo 필드를 사용하며, 기존 MediaField 표시 포맷터를 그대로 이용.
  - 스트림 인벤토리: General을 제외한 Video / Audio / Text / Image / Menu / Other / Unknown 개수를 유형별로 표시.
  - 기존 General 및 개별 트랙의 상세 필드, Additional information, RAW JSON은 유지.
- 설계 원칙:
  - 값이 없는 경우 임의의 값을 만들지 않고 `Not reported` 표시.
  - 코덱/컨테이너 추정이나 트랙 병합 없음.
  - MediaInfo 원본 JSON과 typed raw value는 변경하지 않음.
  - 엔진명은 사용자용 파일 개요에서 제외하며, 진단 정보는 후속 UI 단계에서 별도 위치를 검토.
- 검증 상태:
  - PR #22: [Show file overview before track details](https://github.com/neulbo00/neulbo-media-info/pull/22).
  - GitHub Actions Build #216, Run ID `46807190761`: **completed / success**. ARM64 빌드, 번들 MediaInfo runtime, 합성 WAV smoke test, Finder Services 등록, 서명 검증 및 Artifact 업로드 완료.
  - Artifact: `neulbo-media-info-arm64`, ID `15569267138`, SHA-256 `7c8ef5475067f3c46b7d780f176134d61df96cb01cb92443700b716eaf0bd219`, 만료 2026-12-16 04:05 UTC.
  - [Actions Build #216](https://github.com/neulbo00/neulbo-media-info/actions/runs/46807190761).
  - CI는 앱 빌드/패키징/합성 WAV 실행을 검증했으며 실제 Finder UI에서의 카드 레이아웃, ProRes MOV / MXF 다중 오디오, 좁은 창 크기는 아직 확인 전.
  - 다음 단계: 병합 후 새 main Artifact를 사용자 Mac에서 실제 Finder 우클릭으로 실행해 파일 크기, 컨테이너, Duration, Overall Bit Rate, stream inventory의 표시와 창 크기별 레이아웃 확인.
- 병합: PR #22 squash merge 완료. merge commit `744a385169801a94642ec470b94c9c7e96dd8564`.
- 병합 후 main Build #218, Run ID `46807533422`: **completed / success**. ARM64 build, bundled MediaInfo runtime, synthetic WAV smoke test, Finder Services registration, code signing and artifact upload all passed.
- [Actions Build #218](https://github.com/neulbo00/neulbo-media-info/actions/runs/46807533422).
- main Artifact: `neulbo-media-info-arm64`, ID `15569341899`, size 4,486,037 bytes, SHA-256 `ead09e6629c125dc2c8b5e4cfbdf6349835c267d3218e2a02e49ad193a400fa5`, expires 2026-12-16 04:08 UTC.
- This Artifact contains the merged overview-first UI. It is ad-hoc signed for engineering validation and is not Developer ID signed or notarized.
- PR #22 CI Build #216 성공은 feature branch의 ARM64 빌드/패키징/합성 WAV/Services/signing 확인이며, 실제 사용자 Mac UI 검증은 별도.
- 판정: **OVERVIEW-FIRST UI MERGED / PR CI AND MAIN BUILD #218 PASS / ARTIFACT AVAILABLE / REAL-MAC UI VALIDATION REQUIRED**.


### CHECKPOINT-2026-12-02-031 — 표시값 회귀 테스트 타깃 추가 및 XCTest 호스트 경로 수정

- 날짜: 2026-12-02 (JST)
- 후속 PR: [#23 Add media field formatting regression tests](https://github.com/neulbo00/neulbo-media-info/pull/23)
- 작업 브랜치: `test/media-field-formatting-ci`
- 변경 파일:
  - `project.yml`: macOS `NeulboMediaInfoTests` unit-test target 및 scheme 추가. 앱 모듈 이름을 `NeulboMediaInfo`로 명시.
  - `Tests/NeulboMediaInfoTests/MediaFieldFormattingTests.swift`: Duration, bitrate, sampling rate, dimensions, frame rate, bit depth, file size, raw value 보존 테스트 추가.
  - `.github/workflows/macos-build.yml`: ARM64 Release 빌드 전에 XCTest 실행.
- 최초 검증:
  - PR #21의 최초 Actions run #215 (`46807073942`)는 **FAIL**.
  - XcodeGen project 생성은 성공했으나 `xcodebuild test`가 기본 TEST_HOST 경로에서 앱 실행 파일을 찾지 못해 테스트 실행 전 중단.
  - 원인: 기본 테스트 호스트 경로는 `NeulboMediaInfo.app/Contents/MacOS/NeulboMediaInfo`였지만 실제 앱 이름은 `neulbo MEDIA INFO.app/Contents/MacOS/neulbo MEDIA INFO`.
- 수정:
  - `TEST_HOST`와 `BUNDLE_LOADER`를 실제 앱 번들 및 실행 파일 경로로 명시. 수정 커밋 `51e5c90af25e22137b20bd6c694fe4b0f38fe327`.
  - 최초 PR #21은 닫고 수정 코드를 PR #23으로 재구성. PR #21은 종료 상태이며 PR #23이 후속 PR.
- 현재 상태:
  - PR #23은 열려 있음. 수정된 head에 대한 새 Actions run은 아직 생성/확인되지 않아 XCTest 통과 여부는 **NOT VERIFIED**.
  - 이 테스트는 표시값 formatter 단위 테스트이며 실제 MediaInfo 26.10 JSON fixture parsing / field alias / Finder UI 회귀 테스트는 아님.
  - 테스트 인프라 변경은 통과 CI 확인 전까지 main에 병합하지 않음.
- 판정: **FORMATTER TESTS IMPLEMENTED / TEST_HOST PATH FIXED / PR #23 OPEN / UPDATED-HEAD CI NOT VERIFIED**.

### CHECKPOINT-2026-12-02-032 — PR #22 검증 및 main 배포용 Artifact 재확인

- 날짜: 2026-12-02 (JST)
- PR #22: **MERGED**. Pull request #22 `Show file overview before track details`, merge commit `744a385169801a94642ec470b94c9c7e96dd8564`.
- PR 검증 Build #216, Run ID `46807190761`: **completed / success**.
  - ARM64 빌드, standalone MediaInfo runtime stage/검증, synthetic WAV smoke test, app bundle/Finder Services 등록, code signing/verification, Artifact 업로드 전 단계 성공.
  - PR Artifact ID `15569267138`, SHA-256 `7c8ef5475067f3c46b7d780f176134d61df96cb01cb92443700b716eaf0bd219`.
  - [Actions Build #216](https://github.com/neulbo00/neulbo-media-info/actions/runs/46807190761).
- 병합 후 main Build #218, Run ID `46807533422`: **success**. WORK_LOG CHECKPOINT 030에 기록된 병합 코드 기준 Artifact ID `15569341899`.
- main 최신 Build #220, Run ID `46807764488`: **completed / success**.
  - HEAD commit: `abfd1f532f4cf93416f8c4b77fadf7abb9d70965`.
  - 모든 단계 성공: Apple Silicon runner, ARM64 app build, MediaInfo runtime, synthetic WAV smoke test, Finder Services 등록, signing verification, Artifact upload.
  - Artifact: `neulbo-media-info-arm64`, ID `15570245925`, size 4,486,049 bytes, SHA-256 `64a89f59e20bd28f9cd4349ef50eb224deeb34b75c24e713c3c25ae634d52a6d`, expires 2026-12-16 04:12 UTC.
  - [Actions Build #220](https://github.com/neulbo00/neulbo-media-info/actions/runs/46807764488).
- 검증 범위의 한계:
  - GitHub Actions는 CI runner에서 빌드/패키징, 번들 MediaInfo의 synthetic WAV 실행, Finder Services 선언 및 서명을 확인.
  - 실제 macOS Finder에서 앱을 종료한 상태로 우클릭 서비스를 호출하는 동작, ProRes MOV 및 MXF 실파일의 표시 결과, 다중 오디오 트랙 레이아웃은 아직 사용자 Mac에서 확인해야 함.
  - Artifact는 ad-hoc 서명이며 Developer ID 서명 및 notarization 완료로 간주하지 않음.
- 다음 단계: 최신 main Artifact를 사용자 Mac에 설치하고 Finder 우클릭 → `미디어 정보 보기`로 ProRes MOV와 MXF 실파일을 점검. 결과를 바탕으로 표시값 및 레이아웃 회귀를 확인.
- 판정: **PR #22 MERGED / PR BUILD #216 PASS / MAIN BUILD #220 PASS / LATEST ARM64 ARTIFACT AVAILABLE / REAL-MAC FIXTURE VALIDATION REQUIRED**.


### CHECKPOINT-2026-12-02-034 — PR #23 회귀 테스트 병합 및 main 검증

- 날짜: 2026-12-02 (JST)
- PR #23 `Add media field formatting regression tests`: **MERGED**. Squash merge commit `fca48a96ac5f8f06d4bc7b69c7fab05f0c469bbb`.
- PR #23 최종 head `961a79a81e21e5a490d8fd3ceab7172967d44cf7`, Actions Build #223, Run ID `46813568764`: **completed / success**.
- GitHub Actions Build #221, Run ID `46807787414`: **completed / success**. Model regression tests, ARM64 build, bundled MediaInfo runtime, synthetic WAV, Finder Services registration, signing verification, Artifact upload 모두 성공.
- 병합 후 main Build #224, Run ID `46813635130`: **completed / success**.
  - Model regression tests, ARM64 build, standalone runtime, synthetic WAV, app bundle/Services, signing, Artifact upload 전 단계 성공.
  - Artifact `neulbo-media-info-arm64`, ID `15571318903`, size 4,485,990 bytes, SHA-256 `6b840788e51e88f1f17bd48d37ede2b5a0eee057038197b20bdebb9dea5a43ee`, expires 2026-12-16 05:00 UTC.
  - [Actions Build #224](https://github.com/neulbo00/neulbo-media-info/actions/runs/46813635130).
- 정정: CHECKPOINT-2026-12-02-031의 당시 `PR #23 OPEN / UPDATED-HEAD CI NOT VERIFIED`는 이후 결과로 superseded 됨. PR #23은 병합됐고 XCTest 및 main CI가 통과.
- 판정: **FORMATTER XTEST INFRA MERGED / PR CI PASS / MAIN BUILD #224 PASS / ARTIFACT AVAILABLE**.


### CHECKPOINT-2026-12-02-035 — PR #24 최신 커밋 CI 및 병합 가능 상태 확인

- 날짜: 2026-12-02 (JST)
- PR #24 `Expand technical overview and show duration as frame timecode`: **OPEN / NOT MERGED / MERGEABLE**.
  - PR URL: https://github.com/neulbo00/neulbo-media-info/pull/24
  - 브랜치: `feature/technical-overview-summary-v2`
  - 확인 시점 HEAD: `acf3782d3207169fb2213e404a690f6c50de23db`
  - GitHub Pull Request API: `mergeable=true`, base `main`.
- PR head 및 merge commit 기준 GitHub Actions:
  - Build #229, Run ID `46814096123`: **completed / success**. Model regression tests, ARM64 app build, standalone MediaInfo runtime, synthetic WAV smoke test, app bundle/Finder Services registration, signing verification, Artifact upload 모두 성공.
  - Build #231, Run ID `46814254289`: **completed / success**. PR head의 main 병합 반영 커밋 기준 동일 검증 단계 모두 성공.
  - main 문서 변경 Build #230, Run ID `46814163119`: **completed / success**.
- Build #231 Artifact:
  - `neulbo-media-info-arm64`, ID `15573175780`, size 4,494,007 bytes.
  - SHA-256 `1a72bda59ed95914590688624c95d991b9e17d34f9c73b3b88a3cca1be996df3`.
  - expires 2026-12-16 05:06 UTC.
  - [Actions Build #231](https://github.com/neulbo00/neulbo-media-info/actions/runs/46814254289).
- 검증 범위: PR 최신 코드의 XCTest 및 CI ARM64 빌드/패키징/합성 WAV/Services/signing 단계 성공. 실제 사용자 Mac Finder 우클릭 동작과 ProRes/MXF 실파일 표시 확인은 여전히 별도.
- 병합 여부: 사용자 요청은 상태 확인이므로 PR #24는 병합하지 않고 OPEN 상태 유지.
- 판정: **PR #24 LATEST CI PASS / MERGEABLE / ARTIFACT AVAILABLE / REAL-MAC VALIDATION REQUIRED / NOT MERGED**.

### CHECKPOINT-2026-12-02-033 — 엔진/영상/오디오 기술 요약 및 프레임 타임코드

- 날짜: 2026-12-02 (JST)
- 사용자 요청: 첫 화면 상단에 엔진명과 주요 기술 사양을 먼저 표시하고, 화면 크기, 비디오 코덱/포맷, 오디오 코덱, 오디오 채널 수를 추가. Duration은 `HH;MM;SS;FF` 형태로 표시.
- 작업 브랜치: `feature/technical-overview-summary-v2`.
- 변경 파일:
  - `Sources/NeulboMediaInfo/ContentView.swift`
  - `Sources/NeulboMediaInfo/MediaModels.swift`
  - `Tests/NeulboMediaInfoTests/MediaFieldFormattingTests.swift`
- FILE OVERVIEW 카드 순서/내용:
  - ENGINE (`MediaInspection.engineName`), FILE SIZE, CONTAINER
  - VIDEO SIZE (첫 번째 Video stream의 Width × Height)
  - VIDEO CODEC (Commercial format 우선, 없으면 Format + Profile / CodecID)
  - AUDIO CODEC 및 AUDIO CHANNELS (오디오 트랙별 값, 복수 트랙은 A1/A2 식별자 표시)
  - DURATION (`HH;MM;SS;FF`), OVERALL BIT RATE, STREAM INVENTORY
- Duration 표시:
  - Video stream의 MediaInfo FrameCount가 있으면 이를 우선 사용하고, 없으면 General Duration(ms) × Video FrameRate로 프레임 수를 계산. VFR에서도 보고된 실제 FrameCount를 우선해 단순 평균 프레임레이트 환산 오차를 줄임.
  - 29.97/59.94의 drop-frame 보정은 MediaInfo의 `TimeCode_DropFrame` 값이 명시적으로 Yes/true/1일 때만 적용. 그 외에는 drop-frame을 추정하지 않고 동일한 세미콜론 구분 형식으로 표시.
  - Duration 또는 유효한 FrameRate가 없으면 `Not reported`로 표시. MediaInfo 원본 JSON 및 raw value는 변경하지 않음.
- XCTest 추가: 일반 프레임레이트 타임코드, 29.97 DF minute boundary, 유효하지 않은 Duration/FrameRate 입력 테스트.
- 검증 예정: PR CI에서 XCTest 및 ARM64 빌드/패키징/synthetic WAV/Services/signing 전 단계 확인. 실제 Finder UI 및 ProRes/MXF 실파일 표시는 사용자 Mac 확인이 별도 필요.
- 판정: **TECHNICAL OVERVIEW IMPLEMENTED ON FEATURE BRANCH / FRAME TIMECODE TESTS ADDED / PR CI PENDING / REAL-MAC FIXTURE VALIDATION REQUIRED**.

### CHECKPOINT-2026-12-02-036 — PR #24 병합 및 main 빌드 검증 진행

- 날짜: 2026-12-02 (JST)
- PR #24 `Expand technical overview and show duration as frame timecode`: **MERGED**.
  - PR URL: https://github.com/neulbo00/neulbo-media-info/pull/24
  - Squash merge commit: `bcdbdf62bd5efec7ef63cb0e3e2f410568f8dc22`.
  - 최종 PR head: `4979453cc6078489c288d7fa0a4a0e2f3e3a2a73`.
- 병합 전 최신 PR 검증:
  - Build #231, Run ID `46814254289`: **success**. XCTest, ARM64 빌드, MediaInfo runtime, synthetic WAV, Finder Services, signing, Artifact 업로드 성공.
  - 병합 충돌 해결을 위해 main의 WORK_LOG 변경을 feature branch에 동기화하고 merge ancestry를 반영. 코드 변경은 Build #231에서 검증된 코드와 동일.
- 정정: CHECKPOINT-2026-12-02-035의 당시 `NOT MERGED`는 이후 결과로 superseded 됨. PR #24는 2026-12-02 14:33 JST에 병합 완료.
- 병합 후 main Actions run 및 새 Artifact 생성 상태는 별도 확인 필요. 실제 사용자 Mac Finder 우클릭 실행과 ProRes/MXF 실파일 확인도 별도.
- 판정: **PR #24 MERGED / MAIN POST-MERGE CI PENDING VERIFICATION / REAL-MAC TEST REQUIRED**.


### CHECKPOINT-2026-12-02-037 — PR #24 병합 후 main Build #234 성공 및 최신 Artifact 확보

- 날짜: 2026-12-02 (JST)
- 기준 main 커밋: `bcdbdf62bd5efec7ef63cb0e3e2f410568f8dc22` (PR #24 squash merge).
- GitHub Actions main Build #234, Run ID `46817975837`: **completed / success**.
  - [Actions Build #234](https://github.com/neulbo00/neulbo-media-info/actions/runs/46817975837).
  - XCTest model regression tests, ARM64 app build, standalone MediaInfo runtime stage/verification, synthetic WAV smoke test, app bundle/Finder Services registration, code signing/verification, Artifact upload 모든 단계 성공.
- 최신 ARM64 Artifact:
  - 이름: `neulbo-media-info-arm64`
  - Artifact ID: `15573408637`
  - 크기: 4,493,999 bytes
  - SHA-256: `83af2ef49b2913a700db6ff2466da43a4a31761d4fca353fea7bd3a24d3e99b0 `
  - 생성: 2026-12-02 05:36:03 UTC
  - 만료: 2026-12-16 05:36:01 UTC
- 검증 범위: CI에서 XCTest, ARM64 빌드/패키징, 번들 MediaInfo의 synthetic WAV 분석, Finder Services 등록, 서명 및 Artifact 생성을 확인. 실제 Finder에서 앱을 실행하지 않은 상태의 우클릭 콜드 런치, 정보창 전면 표시, ProRes/MXF 실파일 UI 결과는 사용자 Mac에서 별도 확인해야 함.
- 판정: **PR #24 MERGED / MAIN BUILD #234 PASS / ARM64 ARTIFACT AVAILABLE / REAL-MAC FINDER AND PRORES-MXF UI VALIDATION REQUIRED**.
