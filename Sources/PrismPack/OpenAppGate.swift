import AppKit

/// Beta 4, item 2: updating an app that is open means quitting it first, so
/// ask before anything is queued. Automatic updates already skip open apps.
enum OpenAppGate {
    /// Items whose app is open, and the rest. Only items with an app path can be open.
    static func split(_ items: [UpdateItem], isOpen: (UpdateItem) -> Bool)
        -> (open: [UpdateItem], rest: [UpdateItem]) {
        var open: [UpdateItem] = [], rest: [UpdateItem] = []
        for item in items where item.scriptedInstall {
            if item.appPath != nil, isOpen(item) { open.append(item) } else { rest.append(item) }
        }
        // Items that only open a web page never need the app quit.
        rest += items.filter { !$0.scriptedInstall }
        return (open, rest)
    }

    /// Asked once per open app, so skipping one leaves the others going.
    /// True for Quit and Update, false for Skip.
    @MainActor
    static func ask(_ item: UpdateItem) -> Bool {
        let alert = NSAlert()
        alert.messageText = "\(item.name) is open."
        alert.informativeText = "PrismPack has to quit it before it updates. Save your work before you continue."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Quit and Update")
        alert.addButton(withTitle: "Skip").keyEquivalent = "\u{1b}"
        return alert.runModal() == .alertFirstButtonReturn
    }
}
