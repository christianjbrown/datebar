import AppKit

/// Where the app's main menu goes. NSApplication in the app, a fake in tests.
@MainActor
public protocol MainMenuHolding: AnyObject {
    var mainMenu: NSMenu? { get set }
}

extension NSApplication: MainMenuHolding {}

/// A main menu holding only an Edit menu. The app has no menu bar of its own, so the menu is
/// never seen, but AppKit finds Command-A, C, V, X and Z in it, and without it they do nothing
/// in the add-a-city field.
@MainActor
enum EditMenuFactory {
    /// Never shown, since the app has no menu bar of its own.
    static let title = "Edit"

    struct Command {
        let title: String
        let action: Selector
        let key: String
        let modifiers: NSEvent.ModifierFlags
    }

    static let commands = [
        Command(title: "Undo", action: Selector(("undo:")), key: "z", modifiers: .command),
        Command(title: "Redo", action: Selector(("redo:")), key: "z", modifiers: [.command, .shift]),
        Command(title: "Cut", action: #selector(NSText.cut(_:)), key: "x", modifiers: .command),
        Command(title: "Copy", action: #selector(NSText.copy(_:)), key: "c", modifiers: .command),
        Command(title: "Paste", action: #selector(NSText.paste(_:)), key: "v", modifiers: .command),
        Command(title: "Select All", action: #selector(NSText.selectAll(_:)), key: "a", modifiers: .command),
    ]

    static func make() -> NSMenu {
        let edit = NSMenu(title: title)
        for command in commands {
            let item = NSMenuItem(title: command.title, action: command.action, keyEquivalent: command.key)
            item.keyEquivalentModifierMask = command.modifiers
            edit.addItem(item)
        }
        let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        holder.submenu = edit
        let main = NSMenu()
        main.addItem(holder)
        return main
    }
}
