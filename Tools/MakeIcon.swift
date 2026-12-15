import AppKit

// MARK: - 한/영 전환기 아이콘 생성기
//
// 디자인: macOS 스타일 둥근 사각형(여백 포함) 위에
//         "A" 키캡(뒤)과 "한" 키캡(앞)이 겹쳐 있는 모습
// 출력: 1024x1024 픽셀 마스터 PNG (sips/iconutil로 .icns 변환)

let canvas: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func roundedFont(size: CGFloat) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: .heavy)
    guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
    return NSFont(descriptor: descriptor, size: size) ?? base
}

func hangulFont(size: CGFloat) -> NSFont {
    NSFont(name: "AppleSDGothicNeo-ExtraBold", size: size)
        ?? NSFont(name: "AppleSDGothicNeo-Bold", size: size)
        ?? NSFont.systemFont(ofSize: size, weight: .heavy)
}

struct KeycapStyle {
    var side: NSColor          // 키캡 옆면(아랫부분)
    var faceTop: NSColor       // 윗면 그라데이션 시작
    var faceBottom: NSColor    // 윗면 그라데이션 끝
    var label: NSColor
}

/// 중심 기준으로 회전된 키캡 하나를 그린다.
func drawKeycap(center: NSPoint, size: CGFloat, angle: CGFloat,
                style: KeycapStyle, text: String, font: NSFont) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: center.x, yBy: center.y)
    transform.rotate(byDegrees: angle)
    transform.concat()

    let half = size / 2
    let body = NSRect(x: -half, y: -half, width: size, height: size)
    let radius = size * 0.2

    // 바닥 그림자
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.38)
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.07)
    shadow.shadowBlurRadius = size * 0.12
    shadow.set()
    style.side.setFill()
    NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius).fill()
    NSGraphicsContext.restoreGraphicsState()

    // 윗면 (아래쪽을 더 두껍게 남겨 입체감)
    let face = NSRect(x: -half + size * 0.07, y: -half + size * 0.15,
                      width: size * 0.86, height: size * 0.78)
    let facePath = NSBezierPath(roundedRect: face, xRadius: radius * 0.8, yRadius: radius * 0.8)
    NSGradient(starting: style.faceTop, ending: style.faceBottom)?.draw(in: facePath, angle: -90)

    // 윗면 가장자리 하이라이트
    NSColor.white.withAlphaComponent(0.35).setStroke()
    facePath.lineWidth = size * 0.012
    facePath.stroke()

    // 글자
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: style.label]
    let label = text as NSString
    let glyphBounds = label.boundingRect(
        with: NSSize(width: 10_000, height: 10_000),
        options: [.usesLineFragmentOrigin, .usesDeviceMetrics], attributes: attributes)
    // 실제 글리프 기준으로 윗면 중앙에 맞춤
    // (draw(at:)의 y는 기준선이 아니라 줄 아래끝이므로 descender만큼 보정)
    let origin = NSPoint(x: face.midX - glyphBounds.midX,
                         y: face.midY - glyphBounds.midY + font.descender)
    label.draw(at: origin, withAttributes: attributes)

    NSGraphicsContext.restoreGraphicsState()
}

func renderIcon() -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
    rep.size = NSSize(width: canvas, height: canvas)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high

    // 1) 배경: macOS 아이콘 규격 (1024 캔버스 안 824 크기, 사방 100 여백)
    let bgRect = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: 185, yRadius: 185)

    NSGraphicsContext.saveGraphicsState()
    let outer = NSShadow()
    outer.shadowColor = NSColor.black.withAlphaComponent(0.3)
    outer.shadowOffset = NSSize(width: 0, height: -10)
    outer.shadowBlurRadius = 24
    outer.set()
    color(0x4C5BEF).setFill()
    bgPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    bgPath.addClip()
    NSGradient(colors: [color(0x5B8CFF), color(0x5A5CF0), color(0x7A3FD6)],
               atLocations: [0, 0.5, 1], colorSpace: .sRGB)?.draw(in: bgRect, angle: -60)
    // 왼쪽 위의 은은한 빛
    NSGradient(starting: NSColor.white.withAlphaComponent(0.28),
               ending: NSColor.white.withAlphaComponent(0))?
        .draw(fromCenter: NSPoint(x: 280, y: 860), radius: 0,
              toCenter: NSPoint(x: 280, y: 860), radius: 620, options: [])
    NSGraphicsContext.restoreGraphicsState()

    // 배경 테두리 하이라이트
    NSColor.white.withAlphaComponent(0.18).setStroke()
    bgPath.lineWidth = 3
    bgPath.stroke()

    // 2) 뒤쪽 "A" 키캡 (반투명한 하늘색)
    drawKeycap(center: NSPoint(x: 600, y: 610), size: 340, angle: 10,
               style: KeycapStyle(side: color(0x3B3FB8),
                                  faceTop: color(0xA9C1FF),
                                  faceBottom: color(0x7C8CF8),
                                  label: .white),
               text: "A", font: roundedFont(size: 190))

    // 3) 앞쪽 "한" 키캡 (흰색)
    drawKeycap(center: NSPoint(x: 430, y: 420), size: 380, angle: -7,
               style: KeycapStyle(side: color(0xB7BEDB),
                                  faceTop: color(0xFFFFFF),
                                  faceBottom: color(0xE6EAF7),
                                  label: color(0x2B2F7A)),
               text: "한", font: hangulFont(size: 205))

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

// 출력 경로: 인자[1]로 지정 (예: ./make_icon /path/to/output.png)
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/assets/icon_master.png"

guard let data = renderIcon() else {
    FileHandle.standardError.write("아이콘 렌더링 실패\n".data(using: .utf8)!)
    exit(1)
}

do {
    let url = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
    try data.write(to: url)
    print("✅ 아이콘 생성: \(url.path) (\(data.count) bytes)")
} catch {
    FileHandle.standardError.write("파일 쓰기 실패: \(error)\n".data(using: .utf8)!)
    exit(1)
}
