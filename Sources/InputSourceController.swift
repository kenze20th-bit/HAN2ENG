import Foundation
import Carbon

/// Carbon TIS(Text Input Source) API로 입력 소스를 조회/전환한다.
///
/// 전환 모델 ("한/영" 키와 동일한 동작):
///   - 각 언어 쪽(한국어 / 영어)에서 "마지막으로 사용된" 소스를 기억한다.
///   - 전환 누르면: 현재 쪽 -> 반대편 쪽의 마지막 사용 소스로 이동.
///   - 이렇게 하면 설치된 입력 소스가 여러 개여도
///     사용자가 실제로 쓰던 소스 간을 정확히 토글할 수 있다.
enum InputSourceController {

    // MARK: - 상태 저장 (각 쪽의 마지막 소스 기억)

    private static let defaults = UserDefaults.standard
    private enum Keys {
        static let lastKorean = "han2eng.lastKoreanSourceID"
        static let lastEnglish = "han2eng.lastEnglishSourceID"
    }

    /// 현재 소스를 소속된 쪽(한국어/영어)에 기록
    static func recordCurrentSource() {
        guard let currentID = currentSourceID() else { return }
        if currentSourceIsKorean() {
            defaults.set(currentID, forKey: Keys.lastKorean)
        } else {
            defaults.set(currentID, forKey: Keys.lastEnglish)
        }
    }

    // MARK: - 조회

    /// 현재 선택된 입력 소스의 ID (예: "com.apple.inputmethod.Korean.2SetKorean")
    static func currentSourceID() -> String? {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }
        return id(of: current)
    }

    /// 현재 입력 소스가 한국어 계열(언어에 "ko" 포함)이면 true
    static func currentSourceIsKorean() -> Bool {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return false
        }
        return sourceLanguages(of: current).contains("ko")
    }

    /// 현재 입력 소스의 표시 이름 (예: "2SetKorean", "ABC")
    static func currentSourceDisplayName() -> String {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return "알 수 없음"
        }
        return localizedNames(of: current).first ?? id(of: current) ?? "알 수 없음"
    }

    // MARK: - 전환

    /// 한/영 전환: 현재 쪽 -> 반대편 쪽의 마지막 사용 소스. 성공 시 true.
    @discardableResult
    static func toggleKoreanEnglish() -> Bool {
        let isKorean = currentSourceIsKorean()

        // 반대편 쪽의 마지막 사용 소스. 기억이 없거나 그 소스가 삭제됐으면 기본값.
        let savedID = defaults.string(forKey: isKorean ? Keys.lastEnglish : Keys.lastKorean)
        let target = savedID.flatMap { source(withID: $0) }
            ?? (isKorean ? defaultEnglishID() : defaultKoreanID()).flatMap { source(withID: $0) }

        guard let target, let targetID = id(of: target) else {
            log("전환할 \(isKorean ? "영어" : "한국어") 입력 소스를 찾을 수 없습니다")
            return false
        }

        log("전환: \(currentSourceID() ?? "?") -> \(targetID)")
        let status = TISSelectInputSource(target)
        if status == noErr {
            // 전환 후 상태 갱신
            DispatchQueue.main.async { recordCurrentSource() }
            return true
        } else {
            log("전환 실패: \(targetID) (status: \(status))")
            return false
        }
    }

    // MARK: - 기본값 (상태가 비어 있을 때)

    /// 영어 기본 소스: US > ABC > 그 외 ko 미포함 keylayout
    private static func defaultEnglishID() -> String? {
        let all = selectableSources()
        return firstID(of: all) { id(of: $0) == "com.apple.keylayout.US" }
            ?? firstID(of: all) { id(of: $0) == "com.apple.keylayout.ABC" }
            ?? firstID(of: all) { id(of: $0)?.contains("keylayout") == true && !sourceLanguages(of: $0).contains("ko") }
    }

    /// 한국어 기본 소스: 언어에 "ko"가 포함된 첫 소스
    private static func defaultKoreanID() -> String? {
        let all = selectableSources()
        return firstID(of: all) { sourceLanguages(of: $0).contains("ko") }
    }

    private static func firstID(of sources: [TISInputSource], _ predicate: (TISInputSource) -> Bool) -> String? {
        return sources.first(where: predicate).flatMap { id(of: $0) }
    }

    // MARK: - 헬퍼

    /// 사용자가 켜 둔 입력 소스 중 선택 가능한 것 (설치만 된 소스는 선택할 수 없으므로 제외)
    private static func selectableSources() -> [TISInputSource] {
        let filter = [kTISPropertyInputSourceCategory as String:
                        kTISCategoryKeyboardInputSource as String]
        guard let unmanaged = TISCreateInputSourceList(filter as CFDictionary, false) else {
            return []
        }
        let sources = (unmanaged.takeRetainedValue() as? [TISInputSource]) ?? []
        return sources.filter { isSelectCapable($0) }
    }

    /// ID로 소스 찾기
    private static func source(withID targetID: String) -> TISInputSource? {
        return selectableSources().first(where: { id(of: $0) == targetID })
    }
}

// MARK: - TIS 헬퍼

private func id(of source: TISInputSource) -> String? {
    return stringProperty(source, kTISPropertyInputSourceID)
}

private func sourceLanguages(of source: TISInputSource) -> [String] {
    guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else {
        return []
    }
    return (Unmanaged<CFArray>.fromOpaque(ptr).takeUnretainedValue() as? [String]) ?? []
}

private func localizedNames(of source: TISInputSource) -> [String] {
    guard let ptr = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) else {
        return []
    }
    let name = Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    return [name]
}

private func isSelectCapable(_ source: TISInputSource) -> Bool {
    guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsSelectCapable) else {
        return false
    }
    let cfBoolean = Unmanaged<CFBoolean>.fromOpaque(ptr).takeUnretainedValue()
    return CFBooleanGetValue(cfBoolean)
}

private func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
    guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
    return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
}
