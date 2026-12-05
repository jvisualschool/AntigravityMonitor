<p align="center">
  <img src="Resources/AppIcon_1024.png" width="112" height="112" alt="Antigravity Monitor App Icon" />
</p>

<h1 align="center">Antigravity Monitor</h1>

<p align="center">
  macOS 상단 메뉴 막대(Menu Bar)에서 <strong>Google Antigravity</strong>의<br />
  <strong>5h / Weekly 잔여 쿼터</strong>와 <strong>Context Window 사용량</strong>을 실시간으로 확인하는 초경량 네이티브 SwiftUI 앱
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>한국어</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?logo=swift&logoColor=white" alt="Swift" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-34B24F" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
</p>

<p align="center">
  <img src="Resources/screenshot.png" width="380" alt="Antigravity Monitor Popover Screenshot" />
</p>

---

## 주요 기능

- **상단 메뉴바 듀얼 표시 (`5h` / `wk`)**: 원형 링 게이지와 함께 `5h 93% / wk 56%` 형태로 5시간·주간 잔여 쿼터를 동시에 표시합니다. 잔여율에 따라 링 색상이 초록(`>50%`) · 주황(`20~50%`) · 빨강(`<20%`)으로 자동 변경됩니다.
- **Context Window 실시간 모니터**: Antigravity App · CLI · IDE의 공식 대화 로그(`transcript.jsonl`)를 3초 주기로 경량 감시하여 **Instructions and tools / Conversation / Free** 분할 게이지와 토큰 수, 최근 대화 전환 기능을 제공합니다.
- **좌우 2열 대형 원형 게이지 (`Usage`)**: `Gemini Models`의 `5h limit`과 `Weekly limit`을 대형 원형 링 게이지로 나란히 표시하고, `Resets in ...` 카운트다운을 매초 실시간 갱신합니다.
- **서드파티 모델 그룹 접힘/펼침**: `Claude & GPT Models` 그룹은 기본적으로 접혀 있어 팝오버를 깔끔하게 유지하며, 클릭 시 펼쳐서 상세 게이지를 확인할 수 있습니다.
- **무창 백그라운드 자동 동기화**: 앱 실행 시, 5분 주기, 맥용 Antigravity 앱 대화 업데이트 후(60초 쿨다운), 새로고침 클릭 시 터미널 창을 띄우지 않고 공식 `agy` CLI를 숨겨진 PTY에서 약 4초간 실행해 서버 쿼터를 수신한 뒤 즉시 종료합니다. *(프롬프트 토큰 소모 0)*
- **로컬 토큰 활동 집계**: 최근 5시간 / 최근 7일간의 누적 토큰과 턴 수를 자동 합산합니다.
- **네이티브 편의성**: 커스텀 Lucide 24×24 벡터 아이콘, 다크/라이트 모드 자동 대응, 로그인 시 자동 실행(`LaunchAgent`) 원클릭 토글을 지원합니다.

---

## 요구 사항

- **macOS 13.0 (Ventura) 이상** (Apple Silicon / Intel)
- **Xcode Command Line Tools** (`swiftc` 포함): 미설치 시 `xcode-select --install`
- **Google Antigravity** (App / CLI `agy` — [antigravity.google](https://antigravity.google))
  - 서버 쿼터 자동 동기화를 사용하려면 터미널에서 `agy`로 한 번 로그인되어 있어야 합니다.

---

## 빠른 설치 및 실행

```bash
git clone https://github.com/jvisualschool/AntigravityMonitor.git
cd AntigravityMonitor

chmod +x Scripts/install.sh
./Scripts/install.sh
```

`Scripts/install.sh`는 다음 작업을 자동으로 수행합니다:
1. 공식 `statusLine` 브리지 스크립트(`~/.gemini/antigravity-cli/statusline-bridge.sh`, 권한 `700`) 설치
2. `~/.gemini/antigravity-cli/settings.json`에 `statusLine` 항목 안전 병합 (기존 설정 유지, 권한 `0600`)
3. `AntigravityMonitor.app` 네이티브 앱 번들 빌드 및 로컬 코드 서명

설치 후 실행:
```bash
open ./AntigravityMonitor.app
```

> **Tip**: `/Applications` 폴더로 옮겨 사용하거나, 팝오버 우측 하단의 **번개(`zap`) 아이콘**을 켜면 macOS 로그인 시 자동으로 상단 메뉴바에 실행됩니다.

---

## 동작 원리 (100% 공식 경로 사용)

이 앱은 Antigravity의 내부 비공개 프로세스나 미문서화 RPC를 건드리지 않고 **공식 문서화된 두 가지 경로**만 사용합니다.

| 표시 항목 | 공식 데이터 소스 | 갱신 주기 |
| --- | --- | --- |
| **Context Window & 로컬 활동** | `~/.gemini/antigravity*/brain/<id>/.system_generated/logs/transcript.jsonl` | 3초 (파일 `mtime`/크기 캐싱) |
| **Usage (`5h` / `Weekly` 잔여 쿼터)** | 공식 [CLI `statusLine`](https://antigravity.google/docs/cli/statusline) JSON 브리지 (`~/Library/Application Support/AntigravityMonitor/cli_status.json`) | 앱 시작 시, 5분마다, 대화 갱신 후(60초 쿨다운), 수동 새로고침 시 |

---

## 보안 및 개인정보 보호

- **완전 로컬 동작**: 외부 서버로 어떠한 데이터나 텔레메트리도 전송하지 않습니다.
- **비공식 해킹·프로빙 없음**: 실행 중인 Antigravity 프로세스의 메모리·포트·CSRF 토큰을 추출하거나 비공개 내부 API를 호출하지 않습니다.
- **소유자 전용 파일 권한**: 브리지 스크립트는 `umask 077`과 `mktemp` 원자적 쓰기를 사용하여 캐시 디렉터리(`700`)와 `cli_status.json`(`600`)을 현재 macOS 사용자 계정만 읽을 수 있도록 보호합니다.
- **최소 권한 · 외부 의존성 0**: SwiftUI / AppKit / Foundation / Darwin 표준 프레임워크만 사용하며, 타사 패키지나 AppleScript(Automation) 권한을 요구하지 않습니다.
- **소스 내 민감 정보 없음**: 계정 이메일, 플랜 정보, 대화 경로 등은 런타임에만 로컬에서 읽혀 화면에 표시되며 저장소에 포함되지 않습니다.

---

## 프로젝트 구조

```text
.
├── Sources/
│   ├── AntigravityMonitorApp.swift   # @main SwiftUI MenuBarExtra & 레티나 링 렌더러
│   ├── Models.swift                  # 컨텍스트·쿼터 데이터 모델 및 포매터
│   ├── UsageStore.swift              # 실시간 로그 감시, 캐시 파서, 자동 동기화 스케줄러
│   ├── CLIQuotaSyncer.swift          # 무창 백그라운드 PTY 공식 CLI 원샷 동기화
│   ├── PopoverView.swift             # Context Window · 좌우 대형 게이지 · 활동 요약 UI
│   └── LucideIcon.swift              # 24x24 Lucide 벡터 아이콘 컴포넌트
├── Resources/
│   ├── AppIcon.icns                  # macOS 앱 아이콘 번들 (16px~1024px)
│   ├── AppIcon_1024.png              # 1024x1024 스쿼클 마스터 아이콘
│   ├── logo_source.png               # 원본 로고
│   └── screenshot.png                # README용 팝오버 스크린샷 (이메일 모자이크)
├── Scripts/
│   ├── install.sh                    # 원클릭 브리지 설정 및 앱 빌드 스크립트
│   ├── build_app.sh                  # Swift 컴파일 및 .app 번들 패키징
│   └── statusline-bridge.sh          # 공식 agy statusLine JSON 브리지 (0600 원자적 저장)
├── .gitignore
├── LICENSE
├── README.md                         # 영문 문서
└── README.ko.md                      # 한국어 문서
```

---

## 제거 방법 (Uninstall)

```bash
# 1. 실행 중인 앱 종료
pkill -x AntigravityMonitor 2>/dev/null || true

# 2. 로그인 자동 실행 항목 및 로컬 캐시 제거
rm -f ~/Library/LaunchAgents/com.antigravity.monitor.plist
rm -rf ~/Library/Application\ Support/AntigravityMonitor

# 3. CLI statusLine 브리지 제거 (필요 시 settings.json에서 statusLine 블록 삭제)
rm -f ~/.gemini/antigravity-cli/statusline-bridge.sh
```

---

## 라이선스

이 프로젝트는 [MIT License](LICENSE)를 따릅니다.  
Google Antigravity 이름 및 로고의 권리는 Google에 있으며, 본 프로젝트는 비공식 오픈소스 유틸리티입니다.
