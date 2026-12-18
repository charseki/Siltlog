import AppKit
import SwiftUI
import Carbon.HIToolbox

private var globalHotKeyCallback: ((UInt32) -> Void)?

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    let appState = AppState()

    private var statusItem: NSStatusItem?
    private var mainWindow: NSWindow?
    private var quickEntryWindow: NSWindow?
    private var practiceWindow: NSWindow?

    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyEventHandlerRef: EventHandlerRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)
        setupStatusItem()
        syncHotkey()
        showMainWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        unregisterHotKey()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - 菜单栏

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            if let iconURL = Bundle.main.url(forResource: "menu_icon", withExtension: "png"),
               let icon = NSImage(contentsOf: iconURL) {
                icon.isTemplate = true
                icon.size = NSSize(width: 18, height: 18)
                button.image = icon
            } else {
                let image = NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: "Siltlog")
                image?.isTemplate = true
                button.image = image
            }
            button.toolTip = "Siltlog — 沉淀你的词汇"
        }

        let menu = NSMenu()
        let open = NSMenuItem(title: "打开 Siltlog", action: #selector(menuOpen), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)

        let quick = NSMenuItem(title: "快速录入", action: #selector(menuQuickEntry), keyEquivalent: "l")
        quick.keyEquivalentModifierMask = [.command, .shift]
        quick.target = self
        menu.addItem(quick)

        let review = NSMenuItem(title: "今日复盘", action: #selector(menuTodayReview), keyEquivalent: "r")
        review.target = self
        menu.addItem(review)

        menu.addItem(.separator())

        let about = NSMenuItem(title: "关于 Siltlog", action: #selector(menuAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(title: "退出 Siltlog", action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    @objc private func menuOpen() {
        showMainWindow()
    }

    @objc private func menuQuickEntry() {
        showQuickEntry()
    }

    @objc private func menuTodayReview() {
        appState.selectedSection = .today
        showMainWindow()
    }

    @objc private func menuAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - 窗口

    func showMainWindow() {
        if mainWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Siltlog"
            window.center()
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(
                rootView: RootView().environmentObject(appState)
            )
            mainWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    func showQuickEntry() {
        if quickEntryWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 360, height: 250),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "快速录入 · Siltlog"
            window.level = .floating
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(
                rootView: QuickEntryView(onDone: { [weak self] in
                    self?.quickEntryWindow?.close()
                }).environmentObject(appState)
            )
            quickEntryWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        quickEntryWindow?.center()
        quickEntryWindow?.makeKeyAndOrderFront(nil)
    }

    func openPractice(words: [Word], mode: PracticeMode) {
        if mode != .fill && words.count < 4 {
            let alert = NSAlert()
            alert.messageText = "词库不足"
            alert.informativeText = "选择题需要至少 4 个词条才能生成 4 个选项，请先录入更多单词，或使用「拼写填空」。"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "好")
            alert.runModal()
            return
        }

        let count = appState.data.settings.questionCount
        let questions = ReviewEngine.makeQuestions(pool: words, mode: mode, count: count)
        guard !questions.isEmpty else {
            let alert = NSAlert()
            alert.messageText = "没有可练习的词"
            alert.informativeText = "当前没有词条可以练习。"
            alert.alertStyle = .informational
            alert.addButton(withTitle: "好")
            alert.runModal()
            return
        }

        practiceWindow?.close()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 500),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "\(mode.rawValue) · Siltlog"
        window.center()
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: PracticeView(mode: mode, questions: questions).environmentObject(appState)
        )
        practiceWindow = window
        NSApp.activate(ignoringOtherApps: true)
        practiceWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: - 全局快捷键

    func syncHotkey() {
        if appState.data.settings.hotkeyEnabled {
            registerHotKey()
        } else {
            unregisterHotKey()
        }
    }

    private func registerHotKey() {
        guard hotKeyRef == nil else { return }

        globalHotKeyCallback = { [weak self] id in
            if id == 1 {
                self?.showQuickEntry()
            }
        }

        let hotKeyID = EventHotKeyID(signature: OSType(0x5349_4C54), id: 1)
        let keyCode = UInt32(kVK_ANSI_L)
        let modifiers = UInt32(cmdKey | shiftKey)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            hotKeyRef = ref
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let handler: EventHandlerUPP = { (_, event, _) -> OSStatus in
            guard let event = event else { return noErr }
            var receivedID = EventHotKeyID()
            let getStatus = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &receivedID
            )
            if getStatus == noErr {
                globalHotKeyCallback?(receivedID.id)
            }
            return noErr
        }
        var handlerRef: EventHandlerRef?
        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            nil,
            &handlerRef
        )
        hotKeyEventHandlerRef = handlerRef
    }

    private func unregisterHotKey() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let ref = hotKeyEventHandlerRef {
            RemoveEventHandler(ref)
            hotKeyEventHandlerRef = nil
        }
        globalHotKeyCallback = nil
    }
}
