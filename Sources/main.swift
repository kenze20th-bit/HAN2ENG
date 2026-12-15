import AppKit

// MARK: - 앱 진입점
//
// 메뉴바(액세서리) 앱: Dock 아이콘 없이 상태 표시줄에만 표시된다.

// 두 개가 동시에 실행되면 한 번 누를 때 두 번 전환되므로 하나만 실행한다.
// 잠금은 프로세스가 끝나면 자동으로 풀린다.
let lockPath = NSTemporaryDirectory() + "com.han2eng.toggle.lock"
let lockFD = open(lockPath, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK | O_CLOEXEC, 0o600)
if lockFD < 0 && errno == EWOULDBLOCK {
    log("이미 실행 중이므로 종료합니다.")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

// Dock에 표시하지 않음 (메뉴바 유틸리티)
app.setActivationPolicy(.accessory)

app.run()
