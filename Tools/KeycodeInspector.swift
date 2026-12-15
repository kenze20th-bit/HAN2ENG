import Foundation
import CoreGraphics

// 출력 버퍼링 방지: FileHandle을 사용해서 즉시 출력
func log(_ message: String) {
    if let data = (message + "\n").data(using: .utf8) {
        FileHandle.standardOutput.write(data)
    }
}

log("=== Keycode Inspector ===")
log("각 키를 눌러서 발생 keycode를 확인하세요.")
log("종료: Ctrl+C")
log("")

// CGEventTap을 사용해서 키보드 이벤트 감지
let callback: CGEventTapCallBack = { proxy, type, event, refcon in
    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
    let flags = event.flags

    let eventType: String
    switch type {
    case .keyDown: eventType = "KEYDOWN"
    case .keyUp:   eventType = "KEYUP  "
    case .flagsChanged: eventType = "FLAGS  "
    default:        eventType = "OTHER  "
    }

    // modifier flags 확인
    var flagsStr = ""
    if flags.contains(.maskCommand) { flagsStr += "⌘ " }
    if flags.contains(.maskShift)   { flagsStr += "⇧ " }
    if flags.contains(.maskControl) { flagsStr += "⌃ " }
    if flags.contains(.maskAlternate) { flagsStr += "⌥ " }

    log("[\(eventType)] keycode: \(keyCode) flags: [\(flagsStr)]")

    return Unmanaged.passUnretained(event)
}

// 키보드 이벤트 감지 (keyDown, keyUp, flagsChanged)
let mask = CGEventMask(
    (1 << CGEventType.keyDown.rawValue) |
    (1 << CGEventType.keyUp.rawValue) |
    (1 << CGEventType.flagsChanged.rawValue)
)

// 이벤트 탭 설치
guard let eventTap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,
    options: .listenOnly,
    eventsOfInterest: mask,
    callback: callback,
    userInfo: nil
) else {
    log("❌ 이벤트 탭 생성 실패")
    log("   → 시스템 설정 > 개인정보 보호 > 손쉬운 사용에서")
    log("     실행 중인 터미널 앱에 접근 권한을 부여하세요.")
    exit(1)
}

// RunLoop에 추가
let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: eventTap, enable: true)

log("✅ 감지 시작! 키를 눌러보세요...")
log("")

// RunLoop 실행
CFRunLoopRun()