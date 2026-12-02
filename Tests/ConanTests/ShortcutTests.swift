import XCTest
@testable import ConanCore

final class ShortcutModifierTests: XCTestCase {
    func testSymbolsUseMenuOrder() {
        let modifiers: ShortcutModifiers = [.command, .shift, .option, .control]
        XCTAssertEqual(modifiers.symbols, "⌃⌥⇧⌘")
    }

    func testShortcutDropsNonModifierFlags() {
        let capsLock: UInt32 = 0x0400
        let shortcut = Shortcut(keyCode: KeyCode.t, modifiers: ShortcutModifiers(rawValue: 0x1100 | capsLock))
        XCTAssertEqual(shortcut.modifiers, [.control, .command])
    }

    func testDefaultsAreControlOptionCommand() {
        XCTAssertEqual(ShortcutAction.quickAdd.defaultShortcut, Shortcut(keyCode: KeyCode.t, modifiers: [.control, .option, .command]))
        XCTAssertEqual(ShortcutAction.stopAll.defaultShortcut.keyCode, KeyCode.period)
        XCTAssertEqual(ShortcutAction.resumeAll.defaultShortcut, Shortcut(keyCode: KeyCode.r, modifiers: [.control, .option, .command]))
    }

    func testFixedKeyNames() {
        XCTAssertEqual(Shortcuts.fixedKeyName(KeyCode.space), "Space")
        XCTAssertEqual(Shortcuts.fixedKeyName(0x7A), "F1")
        XCTAssertEqual(Shortcuts.fixedKeyName(0x5A), "F20")
        XCTAssertNil(Shortcuts.fixedKeyName(KeyCode.t))
    }
}

final class ShortcutValidationTests: XCTestCase {
    private let hyper: ShortcutModifiers = [.control, .option, .command]

    private func problem(_ shortcut: Shortcut, for action: ShortcutAction = .quickAdd,
                         assigned: [ShortcutAction: Shortcut] = [:],
                         reserved: Set<Shortcut> = []) -> ShortcutProblem? {
        Shortcuts.problem(with: shortcut, for: action, assigned: assigned, reserved: reserved)
    }

    func testAcceptsControlOptionCommandLetter() {
        XCTAssertNil(problem(Shortcut(keyCode: 0x28, modifiers: hyper)))
    }

    func testRejectsPlainAndShiftOnlyKeys() {
        XCTAssertEqual(problem(Shortcut(keyCode: KeyCode.t, modifiers: [])), .needsModifier)
        XCTAssertEqual(problem(Shortcut(keyCode: KeyCode.t, modifiers: .shift)), .needsModifier)
    }

    func testAllowsFunctionKeyWithoutModifiers() {
        XCTAssertNil(problem(Shortcut(keyCode: 0x60, modifiers: [])))
    }

    func testRejectsCommandAndShiftCommandAsAppMenuShortcuts() {
        XCTAssertEqual(problem(Shortcut(keyCode: KeyCode.t, modifiers: .command)), .appMenuShortcut)
        XCTAssertEqual(problem(Shortcut(keyCode: KeyCode.t, modifiers: [.shift, .command])), .appMenuShortcut)
        XCTAssertNil(problem(Shortcut(keyCode: KeyCode.t, modifiers: [.option, .command])))
    }

    func testRejectsShortcutMacOSUses() {
        let spotlight = Shortcut(keyCode: KeyCode.space, modifiers: .control)
        XCTAssertEqual(problem(spotlight, reserved: [spotlight]), .usedByMacOS)
    }

    func testRejectsShortcutOfTheOtherAction() {
        let taken = ShortcutAction.stopAll.defaultShortcut
        XCTAssertEqual(problem(taken, for: .quickAdd, assigned: [.stopAll: taken]), .usedBy(.stopAll))
    }

    func testReassigningTheSameShortcutToItsOwnActionIsFine() {
        let own = ShortcutAction.quickAdd.defaultShortcut
        XCTAssertNil(problem(own, for: .quickAdd, assigned: [.quickAdd: own]))
    }

    func testUsedByMessageNamesTheAction() {
        XCTAssertEqual(ShortcutProblem.usedBy(.stopAll).message, "Already used for “Stop all projects”.")
    }
}

final class ShortcutSettingsTests: XCTestCase {
    private var suite: String!
    private var defaults: UserDefaults!
    private var settings: ShortcutSettings!

    override func setUp() {
        super.setUp()
        suite = "ShortcutSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        settings = ShortcutSettings(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    func testUnsetShortcutsUseTheDefaults() {
        XCTAssertEqual(settings.shortcut(for: .quickAdd), ShortcutAction.quickAdd.defaultShortcut)
        XCTAssertEqual(settings.all().count, ShortcutAction.allCases.count)
    }

    func testStoresAChangedShortcut() {
        let custom = Shortcut(keyCode: 0x28, modifiers: [.control, .option])
        settings.set(custom, for: .stopAll)
        XCTAssertEqual(ShortcutSettings(defaults: defaults).shortcut(for: .stopAll), custom)
    }

    func testTurnedOffShortcutStaysOff() {
        settings.set(nil, for: .quickAdd)
        XCTAssertNil(settings.shortcut(for: .quickAdd))
        XCTAssertNil(settings.all()[.quickAdd])
    }

    func testUnreadableValueFallsBackToTheDefault() {
        defaults.set(Data("garbage".utf8), forKey: ShortcutSettings.defaultsKey(.quickAdd))
        XCTAssertEqual(settings.shortcut(for: .quickAdd), ShortcutAction.quickAdd.defaultShortcut)
    }

    func testRestoreDefaultsUndoesChanges() {
        settings.set(nil, for: .quickAdd)
        settings.set(Shortcut(keyCode: 0x28, modifiers: [.control, .option]), for: .stopAll)
        settings.restoreDefaults()
        XCTAssertEqual(settings.shortcut(for: .quickAdd), ShortcutAction.quickAdd.defaultShortcut)
        XCTAssertEqual(settings.shortcut(for: .stopAll), ShortcutAction.stopAll.defaultShortcut)
    }
}
