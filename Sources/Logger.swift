import Foundation

/// 콘솔/로그 파일에 즉시 출력하는 로거 (버퍼링 없음)
func log(_ message: String) {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm:ss.SSS"
    let timestamp = formatter.string(from: Date())
    let line = "[\(timestamp)] \(message)\n"
    if let data = line.data(using: .utf8) {
        FileHandle.standardOutput.write(data)
        FileHandle.standardError.write(data)
    }
}
