import AppKit
import Carbon
import ServiceManagement

/// 메뉴바 상태 항목 + 입력 소스 전환 로직을 관리하는 앱 delegate
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem!
    private var sourceObserver: NSObjectProtocol?
    private var permissionTimer: Timer?
    private let watcher = KeyEventWatcher()
    private var tapDetector = RightCommandTapDetector()

    private let headerItem = NSMenuItem(title: "현재: ", action: nil, keyEquivalent: "")
    private let warningItem = NSMenuItem(title: "", action: #selector(resolveWarning(_:)), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "로그인 시 실행", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")

    // MARK: - 수명주기

    func applicationDidFinishLaunching(_ notification: Notification) {
        log("=== 한/영 전환기 (Han/English Toggle) 시작 ===")
        setupStatusItem()
        startKeyWatcher()
        observeInputSourceChanges()
    }

    func applicationWillTerminate(_ notification: Notification) {
        watcher.stop()
        if let sourceObserver { DistributedNotificationCenter.default().removeObserver(sourceObserver) }
        permissionTimer?.invalidate()
    }

    // MARK: - 상태 표시줄 항목

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageOnly
        updateStatusTitle()

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(headerItem)
        menu.addItem(warningItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "한/영 전환", action: #selector(toggleClicked(_:)), keyEquivalent: ""))
        menu.addItem(loginItem)
        menu.addItem(NSMenuItem(title: "키보드 설정 열기…", action: #selector(openKeyboardSettings(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "한/영 전환기 정보", action: #selector(showAbout(_:)), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "종료", action: #selector(quitClicked(_:)), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        statusItem.menu = menu
    }

    /// 상태 표시줄에 현재 입력 언어를 키캡 이미지로 표시 (한국어: 파랑 바탕 "한" / 영어: 빨강 바탕 "A")
    private var shownIsKorean: Bool?
    private func updateStatusTitle() {
        let isKorean = InputSourceController.currentSourceIsKorean()
        guard isKorean != shownIsKorean, let button = statusItem?.button else { return }
        shownIsKorean = isKorean
        button.image = StatusIcon.image(isKorean: isKorean)
        button.toolTip = isKorean ? "한국어 입력" : "영어 입력"
    }

    // MARK: - 키 감지 (오른쪽 Command)

    private func startKeyWatcher() {
        watcher.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case let .rightCommand(isDown, otherModifiersHeld):
                let tapped = self.tapDetector.rightCommandChanged(
                    isDown: isDown,
                    at: ProcessInfo.processInfo.systemUptime,
                    otherModifiersHeld: otherModifiersHeld)
                if tapped { self.performToggle() }
            case .other:
                self.tapDetector.cancel()
            }
        }

        beginWatching()
        if watcher.state == .needsPermission {
            KeyEventWatcher.requestPermission()
            waitForPermission()
        }
    }

    private func beginWatching() {
        watcher.start()
        switch watcher.state {
        case .running:
            log("✅ 감지 시작: 오른쪽 Command(⌘) 단독 탭 → 한/영 전환")
        case .needsPermission:
            log("⚠️ 입력 모니터링 권한이 필요합니다.")
        case .failed:
            log("❌ 키 감지를 시작하지 못했습니다. 앱을 다시 실행해 보세요.")
        case .stopped:
            break
        }
    }

    /// 권한이 허용되면 감지를 시작한다.
    private func waitForPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            guard KeyEventWatcher.hasPermission else { return }
            timer.invalidate()
            self?.beginWatching()
        }
    }

    // MARK: - 전환 동작

    private func performToggle() {
        log("한/영 전환 시도 (Right ⌘)")
        let success = InputSourceController.toggleKoreanEnglish()
        if success {
            log("전환 성공")
        } else {
            log("❌ 입력 소스 전환 실패 (시스템 설정 > 키보드 > 입력 소스 확인)")
        }
        updateStatusTitle()
    }

    // MARK: - 입력 소스 변경 감지 (입력 메뉴, Caps Lock 등 외부에서 바뀌는 경우 포함)

    /// 주기적으로 확인하지 않고, 입력 소스가 바뀔 때 macOS가 보내는 알림만 받는다.
    private func observeInputSourceChanges() {
        InputSourceController.recordCurrentSource()
        let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        sourceObserver = DistributedNotificationCenter.default().addObserver(
            forName: name, object: nil, queue: .main
        ) { [weak self] _ in
            InputSourceController.recordCurrentSource()
            self?.updateStatusTitle()
        }
    }

    // MARK: - NSMenuDelegate (메뉴가 열릴 때 동적 항목 갱신)

    func menuNeedsUpdate(_ menu: NSMenu) {
        // 헤더(현재 소스)와 로그인 항목 체크 표시 갱신
        headerItem.title = "현재: \(InputSourceController.currentSourceDisplayName())"
        loginItem.state = isLaunchAtLoginEnabled() ? .on : .off

        switch watcher.state {
        case .needsPermission:
            warningItem.title = "⚠️ 입력 모니터링 권한 허용…"
            warningItem.isHidden = false
        case .failed:
            warningItem.title = "⚠️ 키 감지 실패 – 다시 시도 (안 되면 앱 재실행)"
            warningItem.isHidden = false
        case .running, .stopped:
            warningItem.isHidden = true
        }
    }

    // MARK: - 액션

    @objc private func toggleClicked(_ sender: NSMenuItem) {
        performToggle()
    }

    @objc private func resolveWarning(_ sender: NSMenuItem) {
        if watcher.state == .needsPermission {
            let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
            if let url { NSWorkspace.shared.open(url) }
        } else {
            beginWatching()
        }
    }

    @objc private func openKeyboardSettings(_ sender: NSMenuItem) {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard")
        if let url { NSWorkspace.shared.open(url) }
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        let newEnabled = !isLaunchAtLoginEnabled()
        do {
            if #available(macOS 13.0, *) {
                if newEnabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                sender.state = newEnabled ? .on : .off
                log("로그인 시 실행: \(newEnabled ? "켬" : "끔")")
            } else {
                showErrorAlert("로그인 시 실행은 macOS 13 이상에서만 지원됩니다.")
            }
        } catch {
            showErrorAlert("로그인 항목을 변경할 수 없습니다: \(error.localizedDescription)")
        }
    }

    @objc private func showAbout(_ sender: NSMenuItem) {
        let alert = NSAlert()
        alert.messageText = "한/영 전환기"
        alert.informativeText = """
        오른쪽 Command(⌘) 키를 짧게 눌렀다 떼면 한/영을 전환합니다.

        • 감지 방식: 키 이벤트 보기 전용 (좌/우 Command 구분)
        • 전환: 한국어 입력기 ↔ 영어 키보드

        © 2026 KIM YOUNGSEOP · MIT License
        """
        alert.alertStyle = .informational
        NSApp.activate(ignoringOtherApps: true)   // 메뉴바 앱은 알림창이 다른 창 뒤에 뜰 수 있음
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }

    @objc private func quitClicked(_ sender: NSMenuItem) {
        log("종료")
        NSApp.terminate(nil)
    }

    // MARK: - 헬퍼

    private func isLaunchAtLoginEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    private func showErrorAlert(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "작업 실패"
        alert.informativeText = message
        alert.alertStyle = .warning
        NSApp.activate(ignoringOtherApps: true)
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }
}
