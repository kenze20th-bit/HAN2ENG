import Foundation

/// 오른쪽 Command를 "단독으로 짧게 눌렀다 뗀" 경우만 판정한다.
///
/// ⌘+C 같은 단축키, ⌘+클릭, 길게 누르기, 다른 수식 키와 함께 누르기는 전환으로 보지 않는다.
struct RightCommandTapDetector {

    /// 이보다 오래 누르면 전환하지 않음
    static let maxTapDuration: TimeInterval = 0.5

    private var pressedAt: TimeInterval?

    /// 오른쪽 Command 상태 변화를 처리하고, 단독 탭이 완성되면 true를 반환한다.
    mutating func rightCommandChanged(isDown: Bool, at time: TimeInterval,
                                      otherModifiersHeld: Bool) -> Bool {
        if isDown {
            pressedAt = otherModifiersHeld ? nil : time
            return false
        }
        defer { pressedAt = nil }
        guard let pressedAt else { return false }
        return time - pressedAt <= Self.maxTapDuration
    }

    /// 다른 키, 마우스 클릭 등이 끼어들면 탭을 취소한다.
    mutating func cancel() {
        pressedAt = nil
    }
}
