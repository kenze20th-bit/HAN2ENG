import AppKit
import Carbon.HIToolbox

/// CGEventTap(보기 전용)으로 키 이벤트를 감지한다.
///
/// - 오른쪽 Command는 keycode 54(kVK_RightCommand), 왼쪽은 55로 구분된다.
/// - 키 입력을 가로채거나 바꾸지 않는 listen-only 탭이라 App Sandbox 안에서도 동작한다.
/// - "입력 모니터링" 권한이 필요하다.
final class KeyEventWatcher {

    enum State: Equatable {
        case stopped
        case running
        case needsPermission
        case failed
    }

    enum Event {
        /// 오른쪽 Command 누름/뗌. otherModifiersHeld: Shift/Control/Option/왼쪽 ⌘가 함께 눌려 있음
        case rightCommand(isDown: Bool, otherModifiersHeld: Bool)
        /// 그 밖의 키 입력, 다른 수식 키 변화, 마우스 클릭/스크롤
        case other
    }

    private(set) var state: State = .stopped
    var onEvent: ((Event) -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // 좌/우를 구분하는 장치별 수식 키 비트 (IOKit NX_DEVICE*KEYMASK)
    private static let rightCommandBit: UInt64 = 0x10
    private static let leftCommandBit: UInt64 = 0x08

    static var hasPermission: Bool { CGPreflightListenEventAccess() }

    /// 시스템의 입력 모니터링 권한 요청 창을 띄운다.
    static func requestPermission() {
        _ = CGRequestListenEventAccess()
    }

    func start() {
        stop()
        guard Self.hasPermission else {
            state = .needsPermission
            return
        }

        let types: [CGEventType] = [.flagsChanged, .keyDown,
                                    .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            state = .failed
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.runLoopSource = source
        state = .running
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        state = .stopped
    }

    fileprivate func handle(_ type: CGEventType, _ event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // 시스템이 탭을 끈 경우 다시 켠다
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            onEvent?(.other)

        case .flagsChanged:
            let keycode = event.getIntegerValueField(.keyboardEventKeycode)
            guard keycode == Int64(kVK_RightCommand) else {
                onEvent?(.other)
                return
            }
            let raw = event.flags.rawValue
            let others = !event.flags.intersection([.maskShift, .maskControl, .maskAlternate]).isEmpty
                || raw & Self.leftCommandBit != 0
            onEvent?(.rightCommand(isDown: raw & Self.rightCommandBit != 0, otherModifiersHeld: others))

        default:
            onEvent?(.other)
        }
    }
}

/// CGEventTap 콜백 (C 호출 컨벤션). 보기 전용이라 이벤트를 그대로 돌려준다.
private func eventTapCallback(
    _ proxy: CGEventTapProxy,
    _ type: CGEventType,
    _ event: CGEvent,
    _ userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let userInfo {
        Unmanaged<KeyEventWatcher>.fromOpaque(userInfo).takeUnretainedValue().handle(type, event)
    }
    return Unmanaged.passUnretained(event)
}
