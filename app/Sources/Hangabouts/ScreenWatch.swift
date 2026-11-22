import AppKit

/// Works out where you're looking, for break-out (Spec 007): the screen holding the front window
/// of the app in front, and whether that window fills the screen (a full-screen app hides the menu bar).
///
/// Uses window bounds and owners only, which macOS gives without the Screen Recording permission.
/// Risk: "fills the screen" is judged from the window frame. A window zoomed to exactly the screen size
/// would count as full screen; a full-screen app whose window is a few points short would not.
enum ScreenWatch {
    struct Front {
        let screen: NSScreen
        let fullScreen: Bool
        let app: String
    }

    static func front() -> Front? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let primary = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]]
        else { return nil }

        // The list runs front to back. The first normal-level window of the app in front is its front window.
        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width > 50, bounds.height > 50
            else { continue }

            // Window bounds have their origin at the top left of the primary screen, y down. AppKit's is bottom left, y up.
            let frame = NSRect(x: bounds.minX, y: primary.frame.maxY - bounds.maxY, width: bounds.width, height: bounds.height)
            guard let screen = NSScreen.screens.max(by: { overlap($0.frame, frame) < overlap($1.frame, frame) }),
                  overlap(screen.frame, frame) > 0
            else { continue }
            let fills = abs(frame.minX - screen.frame.minX) < 1 && abs(frame.maxX - screen.frame.maxX) < 1
                && abs(frame.minY - screen.frame.minY) < 1 && abs(frame.maxY - screen.frame.maxY) < 1
            return Front(screen: screen, fullScreen: fills, app: app.bundleIdentifier ?? app.localizedName ?? "unknown app")
        }
        return nil
    }

    private static func overlap(_ a: NSRect, _ b: NSRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0 : i.width * i.height
    }
}
