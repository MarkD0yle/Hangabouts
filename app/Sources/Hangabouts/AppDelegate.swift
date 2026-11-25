import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    // Must live as long as the app, or the icon disappears at once.
    private var statusItem: NSStatusItem!
    private var creature: CreatureController!
    private let sessions = SessionStore()
    private let server = HookServer()
    private let eventLog = EventLog()
    private let card = CardController()

    /// "Hide for 10 minutes": Snuffler stays up until this time, whatever the sessions say.
    private var snoozedUntil: Date?
    private var snoozeTimer: Timer?
    private static let snoozeLength: TimeInterval = 10 * 60
    private static let fallbackTerminal = "com.apple.Terminal"

    /// Snuffler is hanging under the icon, so the icon shows the empty hole with his rope.
    private var hangingUnderIcon = false
    /// Debug › Icon pose: shows one pose whatever the sessions say. Not saved.
    private var iconPoseOverride: MenuBarIcon.Pose?

    /// Break-out (Spec 007): if a block goes unanswered and the menu bar can't be seen, he drops on your screen once.
    private static let breakOutKey = "breakOut"
    private var breakOutEnabled = UserDefaults.standard.bool(forKey: AppDelegate.breakOutKey) {
        didSet {
            UserDefaults.standard.set(breakOutEnabled, forKey: AppDelegate.breakOutKey)
            scheduleBreakOut()
        }
    }
    private var shortBreakOutTimer = false   // Debug: 20 s instead of 10 min. Not saved.
    private var breakOutDelay: TimeInterval { shortBreakOutTimer ? 20 : 10 * 60 }
    /// After the delay, how often to look again until the menu bar can't be seen.
    private static let breakOutRecheck: TimeInterval = 5
    private var breakOutTimer: Timer?
    /// `since` of the block that has already broken out. Once per block.
    private var brokeOutFor: Date?
    private var breakOutWaitLogged: Date?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength) // the icon is wider than it is tall

        statusItem.button?.setAccessibilityLabel("Hangabouts")
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMainMenu()

        creature = CreatureController(statusItem: statusItem)
        creature.onHangingChanged = { [weak self] hanging in
            self?.hangingUnderIcon = hanging
            self?.updateIcon()
        }
        creature.onClicked = { [weak self] in self?.toggleCard() }
        card.onGoToTerminal = { [weak self] in self?.goToTerminal() }
        card.onHideForTenMinutes = { [weak self] in self?.hideForTenMinutes() }
        updateIcon()

        // The menu is rebuilt each time it opens (menuNeedsUpdate), so the session list is always current.
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        populate(menu)
        statusItem.menu = menu

        sessions.onChange = { [weak self] in self?.sessionsChanged() }
        eventLog.onLog = { [weak self] in self?.creature.log($0) }
        eventLog.open()
        server.onLog = { [weak self] in self?.creature.log($0) }
        server.onEvent = { [weak self] in self?.received($0) }
        server.start()

        // For checking a build from a terminal: Hangabouts --simulate-needs [--simulate-claude] [--open-card] [--then-clear]
        // --short-break-out: the 20 s break-out timer, as Debug › Short break-out timer. Break-out itself must be on.
        if CommandLine.arguments.contains("--short-break-out") { shortBreakOutTimer = true }
        if CommandLine.arguments.contains("--simulate-needs") {
            perform(#selector(simulateNeedsYou), with: nil, afterDelay: 1)
            if CommandLine.arguments.contains("--then-clear") {
                perform(#selector(clearAll), with: nil, afterDelay: 8)
            }
            if CommandLine.arguments.contains("--open-card") {
                perform(#selector(toggleCard), with: nil, afterDelay: 4)
            }
        }
    }

    /// Hanging under the icon: the empty burrow, with the swing's rope running down to the creature panel.
    /// Otherwise the burrow's ambient pose (Spec 007): Empty, Digging, Waiting or Sheepish. Swapped instantly.
    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let barHeight = button.bounds.height > 0 ? button.bounds.height : NSStatusBar.system.thickness
        let label: String
        if hangingUnderIcon && iconPoseOverride == nil {
            button.image = MenuBarIcon.hanging(barHeight: barHeight, ropeWidth: CreatureController.ropeWidthAtFullSize * creature.scale)
            label = "Hanging"
        } else {
            let pose = iconPoseOverride ?? sessions.iconPose
            button.image = MenuBarIcon.image(pose, barHeight: barHeight)
            label = pose.menuLabel
        }
        button.setAccessibilityValue(label)
        if label != lastIconLabel {
            lastIconLabel = label
            creature.log("icon: \(label)")
        }
    }
    private var lastIconLabel: String?

    // MARK: - Hook events (M3)

    private func received(_ event: HookEvent) {
        let stateAfter = sessions.apply(event)
        eventLog.append(event, stateAfter: stateAfter?.rawValue)
        guard let id = event.payload["session_id"] as? String else {
            creature.log("\(event.name) had no session_id; logged and ignored")
            return
        }
        // You just typed into this session, so the app in front is where it lives.
        // (SessionStart would be the natural moment, but it doesn't arrive over HTTP hooks.)
        if event.name == "UserPromptSubmit" || event.name == "SessionStart",
           let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
           front != Bundle.main.bundleIdentifier {
            sessions.noteHostApp(front, for: id)
        }
        // The Claude desktop app gives its sessions tools named mcp__ccd_…; a terminal session never has them.
        // This catches desktop sessions whose prompt we missed, e.g. after Hangabouts restarts.
        if let tool = event.payload["tool_name"] as? String, tool.hasPrefix("mcp__ccd_") {
            sessions.noteHostApp(CardModel.claudeDesktop, for: id)
        }
        if sessions.top?.id == id { card.model.hostApp = sessions.top?.hostApp }
    }

    /// Spec 007: Snuffler drops only when a session needs you. Every other state is the icon's pose.
    private func sessionsChanged() {
        let top = sessions.top
        let pose: CreatureController.Pose? = (top?.state == .needsYou) ? .needs : nil

        let snoozed = snoozedUntil.map { $0 > Date() } ?? false
        creature.present(snoozed ? nil : pose)
        updateIcon()
        scheduleBreakOut()

        // The card follows the session Snuffler speaks for, and goes when he goes.
        if let top, pose != nil, !snoozed {
            card.model.failed = false
            card.model.reason = top.reason
            card.model.folder = top.folderName
            card.model.hostApp = top.hostApp
            card.model.since = top.since
            card.model.othersWaiting = sessions.othersWaiting
            if card.isOpen { card.layout() }
        } else {
            card.close()
        }
    }

    // MARK: - Dock

    /// The app menu a Dock app needs: About, Hide and Quit (⌘Q).
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "Hangabouts")
        appMenu.addItem(withTitle: "About Hangabouts", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Hangabouts", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Hangabouts", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        return main
    }

    /// Clicking the Dock icon opens the menu bar menu, where the sessions are.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem.button?.performClick(nil)
        return false
    }

    /// Right-click on the Dock icon: the same menu as the menu bar icon.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        populate(menu)
        return menu
    }

    // MARK: - Card (M4)

    @objc private func toggleCard() {
        if card.isOpen {
            card.close()
        } else if creature.isShowing, !card.justClosed {
            card.open(under: creature.panelFrame)
        }
    }

    /// Claude Code's "sessions waiting for you" view in the Claude desktop app.
    /// Read from the app's own bundle, not from any docs, so an update may change it.
    private static let claudeWaitingLink = URL(string: "claude://code/needs-input")!

    /// Brings the session's app forward. It can't pick the right window or tab,
    /// except in the Claude desktop app, where a link opens the sessions waiting for you.
    private func goToTerminal() {
        let wanted = sessions.top?.hostApp ?? AppDelegate.fallbackTerminal
        card.close()
        if wanted == CardModel.claudeDesktop {
            NSWorkspace.shared.open(AppDelegate.claudeWaitingLink, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
                guard let error else { return }
                DispatchQueue.main.async {
                    self?.creature.log("Go to Claude link failed: \(error.localizedDescription); bringing the app forward instead")
                    self?.bringForward(wanted)
                }
            }
            return
        }
        bringForward(wanted)
    }

    private func bringForward(_ wanted: String) {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: wanted)
            ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: AppDelegate.fallbackTerminal)
        guard let url else {
            creature.log("Go to terminal: no app found for \(wanted)")
            return
        }
        // Opening an app that is already running just brings it forward.
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { [weak self] _, error in
            guard let error else { return }
            DispatchQueue.main.async { self?.creature.log("Go to terminal failed: \(error.localizedDescription)") }
        }
    }

    /// Sends Snuffler up without clearing any state. He comes back if a session still needs you.
    private func hideForTenMinutes() {
        snoozedUntil = Date().addingTimeInterval(AppDelegate.snoozeLength)
        snoozeTimer?.invalidate()
        snoozeTimer = Timer.scheduledTimer(withTimeInterval: AppDelegate.snoozeLength, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.endSnooze() }
        }
        sessionsChanged()
    }

    private func endSnooze() {
        snoozeTimer?.invalidate()
        snoozeTimer = nil
        guard snoozedUntil != nil else { return }
        snoozedUntil = nil
        sessionsChanged()
    }

    // MARK: - Break-out (Spec 007)

    /// Arms a timer for the block Snuffler speaks for, unless break-out is off, he's hidden, or it already broke out.
    private func scheduleBreakOut() {
        breakOutTimer?.invalidate()
        breakOutTimer = nil
        let snoozed = snoozedUntil.map { $0 > Date() } ?? false
        guard breakOutEnabled, !snoozed, let top = sessions.top, top.state == .needsYou, brokeOutFor != top.since else { return }
        let due = max(top.since.addingTimeInterval(breakOutDelay), Date())
        let timer = Timer(fire: due, interval: AppDelegate.breakOutRecheck, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkBreakOut() }
        }
        RunLoop.main.add(timer, forMode: .common)
        breakOutTimer = timer
    }

    /// The block has waited long enough. If you can't see the menu bar, Snuffler drops on the screen you're using.
    /// If you can, look again in a few seconds: you may go full screen or turn to the other monitor later.
    private func checkBreakOut() {
        guard let top = sessions.top, top.state == .needsYou, brokeOutFor != top.since, creature.isShowing else {
            breakOutTimer?.invalidate()
            breakOutTimer = nil
            return
        }
        guard let front = ScreenWatch.front() else { return } // nothing in front we can place; try again
        let iconScreen = creature.iconScreen
        let otherScreen = iconScreen.map { $0.frame != front.screen.frame } ?? true
        // --break-out-anywhere (terminal checks only): act as if the menu bar can't be seen.
        let forced = CommandLine.arguments.contains("--break-out-anywhere")
        guard front.fullScreen || otherScreen || forced else {
            // The menu bar is in view. Say so once per block, then keep looking quietly.
            if breakOutWaitLogged != top.since {
                breakOutWaitLogged = top.since
                creature.log("Break-out: due, but \(front.app) is on the icon's screen and not full screen; watching")
            }
            return
        }
        brokeOutFor = top.since
        breakOutTimer?.invalidate()
        breakOutTimer = nil
        let why = front.fullScreen ? "is full screen" : otherScreen ? "is on another screen" : "is in view, but --break-out-anywhere"
        creature.log("Break-out: \(front.app) \(why)")
        creature.breakOut(onto: front.screen, fullScreen: front.fullScreen)
    }

    @objc private func toggleBreakOut(_ sender: NSMenuItem) {
        breakOutEnabled.toggle()
    }

    @objc private func toggleShortBreakOutTimer(_ sender: NSMenuItem) {
        shortBreakOutTimer.toggle()
        scheduleBreakOut()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        populate(menu)
    }

    /// Opening the menu means you've seen every finished session: the icon stops showing Waiting for them.
    func menuWillOpen(_ menu: NSMenu) {
        guard menu === statusItem.menu else { return }
        sessions.markFinishedSeen()
    }

    @objc private func setNeedsYouSource(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let source = NeedsYouSource(rawValue: raw) else { return }
        sessions.needsYouSource = source
    }

    @objc private func openEventLog() {
        eventLog.open() // makes sure the file exists
        NSWorkspace.shared.open(eventLog.url)
    }

    // MARK: - Debug actions

    @objc private func simulateNeedsYou() {
        endSnooze() // a debug action should always be visible
        // Already simulated: give him a push instead, as in M2.
        if !sessions.simulateNeedsYou() { creature.nudge() }
        // --simulate-claude: pretend the simulated session lives in the Claude desktop app.
        if CommandLine.arguments.contains("--simulate-claude") {
            sessions.noteHostApp(CardModel.claudeDesktop, for: SessionStore.debugSessionID)
            card.model.hostApp = CardModel.claudeDesktop
        }
    }

    @objc private func simulateFailed() {
        sessions.simulate(.failed, reason: "rate limit (simulated)")
    }

    @objc private func simulateDone() {
        sessions.simulate(.done)
    }

    @objc private func simulateWorking() {
        sessions.simulate(.working)
    }

    @objc private func setIconPose(_ sender: NSMenuItem) {
        iconPoseOverride = (sender.representedObject as? String).flatMap(MenuBarIcon.Pose.init(rawValue:))
        updateIcon()
    }

    /// Debug › Icon pose. "Automatic" follows the sessions.
    private func iconPoseMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Icon pose", action: nil, keyEquivalent: "")
        let menu = NSMenu()
        menu.autoenablesItems = false
        let automatic = action("Automatic", #selector(setIconPose(_:)))
        automatic.state = iconPoseOverride == nil ? .on : .off
        menu.addItem(automatic)
        for pose in MenuBarIcon.Pose.allCases {
            let option = action(pose.menuLabel, #selector(setIconPose(_:)))
            option.representedObject = pose.rawValue
            option.state = (pose == iconPoseOverride) ? .on : .off
            menu.addItem(option)
        }
        item.submenu = menu
        return item
    }

    @objc private func simulateNeedsYouDelayed() {
        // Gives the human time to click into another app and start typing (focus test M2-5).
        perform(#selector(simulateNeedsYou), with: nil, afterDelay: 5)
    }

    @objc private func clearAll() {
        endSnooze()
        sessions.clearAll()
    }

    @objc private func setSize(_ sender: NSMenuItem) {
        creature.setScale(CGFloat(sender.tag) / 100)
        sender.menu?.items.forEach { $0.state = ($0 === sender) ? .on : .off }
        updateIcon() // the rope in the icon follows his size
    }

    @objc private func toggleIdleLife(_ sender: NSMenuItem) {
        creature.setIdleLife(!creature.idleLife)
        sender.state = creature.idleLife ? .on : .off
    }

    @objc private func pump() {
        creature.pump()
    }

    @objc private func swapArms() {
        creature.swapArms()
    }

    @objc private func toggleTired(_ sender: NSMenuItem) {
        creature.setTired(!creature.tired)
        sender.state = creature.tired ? .on : .off
    }

    /// Debug › Size submenu. Tags are percentages.
    private func sizeMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        let menu = NSMenu()
        menu.autoenablesItems = false
        let current = Int((creature.scale * 100).rounded())
        for (title, percent) in [("Tiny (25%)", 25), ("Small (35%)", 35), ("Medium (50%)", 50), ("Large (70%)", 70), ("Full (100%)", 100)] {
            let option = action(title, #selector(setSize(_:)))
            option.tag = percent
            option.state = (percent == current) ? .on : .off
            menu.addItem(option)
        }
        item.submenu = menu
        return item
    }

    // Items for later milestones are present but disabled.
    private func populate(_ menu: NSMenu) {
        let title = NSMenuItem(title: "Hangabouts", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())

        switch server.status {
        case .portInUse: menu.addItem(disabled("Port \(HookServer.port) in use"))
        case .failed: menu.addItem(disabled("Hook server not running"))
        case .starting, .listening: break
        }
        let list = sessions.ordered
        if list.isEmpty { menu.addItem(disabled("No sessions yet")) }
        for session in list {
            // Failed no longer hangs with a card (Spec 007), so its reason shows here.
            let reason = (session.state == .failed) ? session.reason.map { ": \($0)" } ?? "" : ""
            menu.addItem(disabled("\(session.folderName) – \(session.state.menuLabel)\(reason)"))
        }
        menu.addItem(.separator())

        let breakOut = action("If I miss a block, show Snuffler on my screen", #selector(toggleBreakOut(_:)))
        breakOut.state = breakOutEnabled ? .on : .off
        menu.addItem(breakOut)

        let hide = disabled("Hide Hangabouts") // built in M5
        hide.keyEquivalent = "h"
        hide.keyEquivalentModifierMask = [.control, .option]
        menu.addItem(hide)

        let source = NSMenuItem(title: "Needs you comes from", action: nil, keyEquivalent: "")
        let sourceMenu = NSMenu()
        sourceMenu.autoenablesItems = false
        for option in NeedsYouSource.allCases {
            let item = action(option.menuLabel, #selector(setNeedsYouSource(_:)))
            item.representedObject = option.rawValue
            item.state = (option == sessions.needsYouSource) ? .on : .off
            sourceMenu.addItem(item)
        }
        source.submenu = sourceMenu
        menu.addItem(source)

        let debug = NSMenuItem(title: "Debug", action: nil, keyEquivalent: "")
        let debugMenu = NSMenu()
        debugMenu.autoenablesItems = false
        debugMenu.addItem(action("Simulate Needs you", #selector(simulateNeedsYou)))
        debugMenu.addItem(action("Simulate Needs you in 5 s", #selector(simulateNeedsYouDelayed))) // debug-only, focus test
        debugMenu.addItem(action("Simulate Failed", #selector(simulateFailed)))   // Spec 007: icon goes Sheepish
        debugMenu.addItem(action("Simulate Done", #selector(simulateDone)))       // Spec 007: icon goes Waiting
        debugMenu.addItem(action("Simulate Working", #selector(simulateWorking))) // Spec 007: icon goes Digging
        debugMenu.addItem(action("Clear all", #selector(clearAll)))
        debugMenu.addItem(iconPoseMenuItem())
        let shortBreakOut = action("Short break-out timer (20 s)", #selector(toggleShortBreakOutTimer(_:)))
        shortBreakOut.state = shortBreakOutTimer ? .on : .off
        debugMenu.addItem(shortBreakOut)
        debugMenu.addItem(sizeMenuItem())
        let idle = action("Idle life (blink, sniff, pump, swap arms)", #selector(toggleIdleLife(_:))) // debug-only, off by default
        idle.state = creature.idleLife ? .on : .off
        debugMenu.addItem(idle)
        debugMenu.addItem(action("Pump", #selector(pump)))            // Spec 004
        debugMenu.addItem(action("Swap arms", #selector(swapArms)))   // Spec 004
        let tired = action("Tired (swap arms every 9 s)", #selector(toggleTired(_:))) // Spec 004, off by default
        tired.state = creature.tired ? .on : .off
        debugMenu.addItem(tired)
        debugMenu.addItem(disabled("Short escalation timers")) // M5
        debugMenu.addItem(action("Open event log", #selector(openEventLog)))
        debug.submenu = debugMenu
        menu.addItem(debug)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Hangabouts", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func action(_ title: String, _ selector: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        item.target = self
        item.isEnabled = true
        return item
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
