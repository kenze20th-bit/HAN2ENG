import AppKit

/// 메뉴바에 표시할 키캡 모양 이미지.
///
/// - 한국어: 파랑 바탕에 빨간 "한"
/// - 영어:   빨강 바탕에 파란 "A"
///
/// 색이 있는 이미지라 다크/라이트 모드와 관계없이 같은 색으로 보인다.
/// 바탕은 진하게, 글자는 밝게 해서 빨강/파랑이 겹쳐도 글자가 잘 보이게 했다.
enum StatusIcon {

    private static let size = NSSize(width: 21, height: 16)
    private static let korean = make(isKorean: true)
    private static let english = make(isKorean: false)

    static func image(isKorean: Bool) -> NSImage {
        isKorean ? korean : english
    }

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    private static func make(isKorean: Bool) -> NSImage {
        let background = isKorean ? color(0x1D4ED8) : color(0xC81E3A)   // 진한 파랑 / 진한 빨강
        let foreground = isKorean ? color(0xFF6B6B) : color(0xBFDBFE)   // 밝은 빨강 / 밝은 파랑
        let text: NSString = isKorean ? "한" : "A"
        let font = isKorean
            ? (NSFont(name: "AppleSDGothicNeo-ExtraBold", size: 11.5) ?? .systemFont(ofSize: 11.5, weight: .heavy))
            : roundedFont(size: 11, weight: .heavy)

        let image = NSImage(size: size, flipped: false) { bounds in
            let cap = bounds.insetBy(dx: 1, dy: 1)
            background.setFill()
            NSBezierPath(roundedRect: cap, xRadius: 4, yRadius: 4).fill()

            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: foreground]
            let glyph = text.boundingRect(with: bounds.size,
                                          options: [.usesLineFragmentOrigin, .usesDeviceMetrics],
                                          attributes: attributes)
            // draw(at:)의 y는 기준선이 아니라 줄 아래끝이므로 descender만큼 보정
            let origin = NSPoint(x: (cap.midX - glyph.midX).rounded(),
                                 y: (cap.midY - glyph.midY + font.descender).rounded())
            text.draw(at: origin, withAttributes: attributes)
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = isKorean ? "한국어 입력" : "영어 입력"
        return image
    }

    private static func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return NSFont(descriptor: descriptor, size: size) ?? base
    }
}
