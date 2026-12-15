# 한/영 전환기 (Han/English Toggle)

**오른쪽 Command(⌘) 키**를 짧게 눌렀다 떼면 **한/영 입력 소스가 전환**되는 macOS 유틸리티입니다.
Karabiner-Elements 없이 동작하는 가벼운 메뉴바 앱입니다 (메모리 약 13MB).

<img src="assets/icon_master.png" width="128" alt="한영전환기 아이콘">

## 설치

1. [Releases](../../releases)에서 `HAN2ENG.dmg`를 받아 엽니다.
   (`HAN2ENG.zip`을 받아 압축을 풀어도 됩니다.)
2. `한영전환기.app`을 옆의 **응용 프로그램** 폴더로 끌어다 놓습니다.
3. 개발자 인증서로 서명하지 않은 앱이라 처음 열 때 macOS가 막습니다. 터미널에서 다음을 실행한 뒤 여세요:

   ```bash
   xattr -dr com.apple.quarantine /Applications/한영전환기.app
   ```

   또는 앱을 열려고 시도한 뒤 **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 누릅니다.
4. **입력 모니터링** 권한을 허용합니다 (아래 [사용법](#사용법) 참고).

요구 사항: macOS 13 이상

## 키 감지 방식

보기 전용(listen-only) `CGEventTap`으로 키 이벤트를 감지합니다.
키 입력을 가로채거나 바꾸지 않으므로 App Sandbox 안에서도 동작합니다.

- 왼쪽 Command = keycode `55`
- 오른쪽 Command = keycode `54` (`kVK_RightCommand`)

누름/뗌은 `flagsChanged` 이벤트의 장치별 수식 키 비트(오른쪽 ⌘ `0x10`)로 판정합니다.

## 파일 구조

```
HAN2ENG/
├── Sources/
│   ├── main.swift                  # 엔트리포인트, 중복 실행 방지
│   ├── AppDelegate.swift           # 메뉴바 항목, 키 감지 → 소스 전환
│   ├── RightCommandTapDetector.swift # 오른쪽 ⌘ 단독 탭 판정
│   ├── Logger.swift                # 로그 출력
│   ├── KeyEventWatcher.swift      # CGEventTap(보기 전용)으로 키 이벤트 감지
│   ├── StatusIcon.swift           # 메뉴바 키캡 이미지
│   └── InputSourceController.swift # Carbon TIS API로 입력 소스 전환
├── Tools/
│   └── KeycodeInspector.swift     # (참고용) CGEvent keycode 검사기
├── HAN2ENG.entitlements          # App Sandbox 설정
├── agent/                        # (앱스토어 외 직접 배포용)
│   ├── com.han2eng.toggle.plist  # LaunchAgent 설정
│   └── install.sh                 # 자동 시작 설치/제거
├── build.sh                      # 빌드 스크립트
└── README.md
```

## 빌드

```bash
./build.sh
```

결과물: `build/한영전환기.app`, 배포용 `build/HAN2ENG.dmg`, `build/HAN2ENG.zip`

Xcode(또는 Command Line Tools)가 필요합니다.

## 사용법

### 1. 실행

```bash
open build/한영전환기.app
```

메뉴바에 현재 입력 언어가 키캡 모양으로 표시됩니다 (한국어: 파랑 바탕에 빨간 "한", 영어: 빨강 바탕에 파란 "A"). 종료는 메뉴의 **종료**를 사용하세요.

### 2. 권한 부여 (최초 1회)

시스템 설정 → 개인정보 보호 및 보안 → **입력 모니터링**에서 **한영전환기**를 허용하세요.
허용한 뒤에도 동작하지 않으면 앱을 종료하고 다시 실행하세요.

다시 빌드하면 서명이 바뀌어 권한을 다시 허용해야 할 수 있습니다.
목록에 이미 켜져 있는데 동작하지 않으면 항목을 삭제(−)한 뒤 다시 추가하세요.

### 3. 로그인 시 자동 실행 (선택)

메뉴의 **로그인 시 실행**을 켜세요.

`agent/install.sh`(LaunchAgent)는 앱스토어 버전에서는 쓸 수 없으며, 직접 배포할 때만 사용합니다. 둘 중 하나만 쓰면 됩니다.

```bash
./agent/install.sh install    # 설치
./agent/install.sh uninstall  # 제거
```

## 동작 원리

1. `CGEventTap`(보기 전용)이 키보드·마우스 이벤트를 구독
2. 오른쪽 Command(keycode `54`)를 **단독으로 0.5초 이내에 눌렀다 뗌** 감지
3. `TIS` API로 현재 입력 소스 확인:
   - 한국어 소스면 → 영어 키보드 레이아웃 선택
   - 영어 소스면 → 한국어 입력기 선택
4. `TISSelectInputSource()`로 전환 실행

## 제한 사항

- 오른쪽 Command 키는 **수식 키로도 계속 동작**합니다.
  ⌘+C 같은 단축키, ⌘+클릭, 길게 누르기로는 전환되지 않습니다
- 입력 소스 전환만 수행하며, 키 입력 자체를 가로채지(차단) 않습니다

## Mac App Store 제출

- `APP_STORE=1 ./build.sh`로 빌드하면 App Sandbox entitlements로 서명합니다. 기본 빌드는 샌드박스 없이 ad-hoc 서명합니다.
- 제출하려면 Apple Developer Program 가입 후, 배포용 인증서로 서명하고 App Store Connect에 업로드해야 합니다.
  보통 Xcode 프로젝트로 옮겨 **Product → Archive**로 제출하는 방법이 가장 간단합니다.
- 다시 빌드하면 서명이 바뀌어 입력 모니터링 권한을 다시 허용해야 할 수 있습니다.

## 문제 해결

**"입력 소스 전환 실패"가 나오면:**
1. 시스템 설정 → 키보드 → 입력 소스 에서 '한국어'와 '영어(US)' 등이 추가되어 있는지 확인

**오른쪽 ⌘를 눌러도 반응이 없으면:**
- 메뉴에 ⚠️ 항목이 있는지 확인하고, 입력 모니터링 권한을 허용

**"한국어 입력기를 찾을 수 없습니다"가 나오면:**
- macOS 설정 → 키보드 → 입력 소스 → '한국어' 추가 후 재시도

## 라이선스

[MIT](LICENSE) © 2026 KIM YOUNGSEOP
