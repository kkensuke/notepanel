// Assertion-based checks for NotepanelCore. Run with `swift run NotepanelChecks`.
// They stand in for XCTest, which the Command Line Tools don't include.
import CoreGraphics
import Foundation
import NotepanelCore

var failures = 0

func fail(_ message: String, _ line: Int) {
    print("FAIL (line \(line)): \(message)")
    failures += 1
}

func check(_ condition: @autoclosure () throws -> Bool, _ label: String, line: Int = #line) {
    do {
        if try !condition() { fail(label, line) }
    } catch {
        fail("\(label), threw \(error)", line)
    }
}

func equal<T: Equatable>(_ actual: @autoclosure () throws -> T, _ expected: T, line: Int = #line) {
    do {
        let value = try actual()
        if value != expected { fail("got \(value), expected \(expected)", line) }
    } catch {
        fail("threw \(error), expected \(expected)", line)
    }
}

func throwsError<E: Error & Equatable, R>(_ expected: E, line: Int = #line, _ body: () throws -> R) {
    do {
        _ = try body()
        fail("no error, expected \(expected)", line)
    } catch let error as E where error == expected {
        return
    } catch {
        fail("threw \(error), expected \(expected)", line)
    }
}

/// Runs `body` with a fresh folder that is removed afterwards.
func inFolder(line: Int = #line, _ body: (URL) throws -> Void) {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    do {
        try body(folder)
    } catch {
        fail("threw \(error)", line)
    }
}

struct Missing: Error {}

func unwrapped<T>(_ value: T?) throws -> T {
    guard let value else { throw Missing() }
    return value
}

func contents(_ store: NoteStore, _ name: String) throws -> String {
    try String(contentsOf: store.url(name), encoding: .utf8)
}

// MARK: - Names

equal(titleFromText("\n\n# Shopping **list**\n- milk"), "Shopping list")
equal(titleFromText("- [ ] Call Sam"), "Call Sam")
equal(titleFromText("1. First"), "First")
equal(titleFromText("Q3/Q4: plans"), "Q3-Q4- plans")
equal(titleFromText("...dots"), "dots")
equal(titleFromText("  \n"), nil)
equal(titleFromText(String(repeating: "a", count: 100))?.count, 80)

check(isUntitled("Untitled"), "Untitled")
check(isUntitled("Untitled 12"), "Untitled 12")
check(!isUntitled("Untitled ideas"), "Untitled ideas")
check(followsFirstLine(name: "Untitled 3", savedText: "anything"), "untitled follows")
check(followsFirstLine(name: "Shopping", savedText: "# Shopping\nmilk"), "the saved title follows")
check(followsFirstLine(name: "Shopping 2", savedText: "Shopping"), "a numbered title follows")
check(!followsFirstLine(name: "Groceries", savedText: "Shopping"), "a name the user gave stays")
check(!followsFirstLine(name: "Shopping", savedText: ""), "no first line, no following")

let taken: Set = ["Untitled", "Untitled 2"]
equal(makeUniqueName("Untitled") { taken.contains($0) }, "Untitled 3")
equal(makeUniqueName("Plan") { taken.contains($0) }, "Plan")

equal(validNoteName("  Meeting notes \n"), "Meeting notes")
equal(validNoteName(" "), nil)
equal(validNoteName(".hidden"), nil)
equal(validNoteName("a/b"), nil)
equal(validNoteName("a:b"), nil)
// The limit is in UTF-8 bytes, and "\u{3042}" takes three.
check(validNoteName(String(repeating: "\u{3042}", count: 80)) != nil, "240 bytes is allowed")
equal(validNoteName(String(repeating: "\u{3042}", count: 81)), nil)

let date = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 11, day: 7, hour: 15, minute: 30)
equal(conflictName("Plan", date: date.date!), "Plan (conflict 2026-11-07 1530)")
equal(oldHistoryName("Plan", date: date.date!), "Plan (old 2026-11-07 1530)")
// A name as long as a name may be is cut short, so the dated name is no longer than that.
let longest = String(repeating: "\u{3042}", count: 80)
equal(conflictName(longest, date: date.date!).utf8.count, 240)
check(conflictName(longest, date: date.date!).hasSuffix("\u{3042} (conflict 2026-11-07 1530)"), "the date is kept")
check(oldHistoryName(longest, date: date.date!).utf8.count <= 240, "an old history's name fits")

// MARK: - Versions

// A version's name holds its offset from UTC, so any time zone reads the same moment from it.
var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(identifier: "UTC")!
let moment = utc.date(from: DateComponents(year: 2026, month: 11, day: 14, hour: 11, minute: 30))!
equal(versionDate("2026-11-14 203000 +0900"), moment)
equal(versionDate("2026-11-14 113000 +0000"), moment)
equal(versionDate("2026-11-14 203000 +0900 2"), moment)
equal(versionDate(versionName(moment)), moment)
equal(versionDate("2026-11-14 203000"), nil)
equal(versionDate("2026-11-14 203000 +0900x"), nil)
equal(versionDate("notes"), nil)

// All from the last hour stay; then the newest in each hour, day and week, up to the limit.
let minute: TimeInterval = 60, hour = 60 * minute, day = 24 * hour, week = 7 * day
let now = Date(timeIntervalSince1970: 2900 * week)  // On an hour, a day and a week's start.
let ago = { (seconds: TimeInterval) in now.addingTimeInterval(-seconds) }
let versions = [
    ago(10 * minute), ago(50 * minute),  // The last hour: both stay.
    ago(80 * minute), ago(110 * minute),  // The same hour: the newer stays.
    ago(3 * day - 5 * hour), ago(3 * day - hour),  // The same day.
    ago(3 * week - 2 * day), ago(3 * week - day),  // The same week.
    ago(400 * day),
]
let forever: Set = [
    ago(10 * minute), ago(50 * minute), ago(80 * minute), ago(3 * day - 5 * hour), ago(3 * week - 2 * day),
    ago(400 * day),
]
equal(versionsToKeep(versions, now: now, limit: nil), forever)
let oneYear = KeepHistory.oneYear.limit
equal(versionsToKeep(versions, now: now, limit: oneYear), forever.subtracting([ago(400 * day)]))
// Thinning what's left changes nothing.
equal(versionsToKeep(Array(forever), now: now, limit: nil), forever)

// settings.json says how long; anything else keeps versions forever.
equal(KeepHistory(settings: Data(#"{"keepHistory": "1 year"}"#.utf8)), .oneYear)
equal(KeepHistory(settings: Data(#"{"keepHistory": "forever"}"#.utf8)), .forever)
equal(KeepHistory(settings: Data(#"{"keepHistory": "2 years"}"#.utf8)), .forever)
equal(KeepHistory(settings: Data("{".utf8)), .forever)
equal(KeepHistory(settings: nil), .forever)

// MARK: - Default place

// A display to the right of the main one, with the Dock along its bottom.
let display = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
let visible = CGRect(x: 1440, y: 70, width: 1920, height: 985)
let firstSize = CGSize(width: 480, height: 388)
let centered = CGRect(x: 2160, y: 369, width: 480, height: 388)
// A saved frame moves with its display.
equal(
    placeOnDisplay(saved: CGRect(x: 100, y: 200, width: 600, height: 400), size: firstSize, display: display, visible: visible),
    CGRect(x: 1540, y: 200, width: 600, height: 400))
// One that no longer fits, after the display got smaller, is moved inside.
equal(
    placeOnDisplay(saved: CGRect(x: 1500, y: 800, width: 600, height: 400), size: firstSize, display: display, visible: visible),
    CGRect(x: 2760, y: 680, width: 600, height: 400))
// One bigger than the display, or none, gives the first size, centered.
equal(
    placeOnDisplay(saved: CGRect(x: 0, y: 0, width: 2000, height: 400), size: firstSize, display: display, visible: visible),
    centered)
equal(placeOnDisplay(saved: nil, size: firstSize, display: display, visible: visible), centered)
// A second ⌃⌘M goes back while the panel is where the first put it, give or take a saved frame's
// rounding, but not once it has moved or changed size by a point.
let placed = CGRect(x: 1540, y: 200, width: 600, height: 400)
check(isSameFrame(placed, CGRect(x: 1540.5, y: 199.5, width: 600, height: 400)), "rounded frame")
check(!isSameFrame(placed, CGRect(x: 1541, y: 200, width: 600, height: 400)), "moved a point")
check(!isSameFrame(placed, CGRect(x: 1540, y: 200, width: 600, height: 401)), "taller by a point")

// MARK: - Shortcuts

// One in the panel needs ⌘ or ⌃; one from any app needs ⌃ or ⌥, or ⌘ with another modifier.
let modifiers: [ShortcutModifiers] = [
    [], [.shift], [.option], [.shift, .option], [.command], [.shift, .command], [.option, .command], [.control],
]
equal(modifiers.map { allowsShortcut($0, global: false) }, [false, false, false, false, true, true, true, true])
equal(modifiers.map { allowsShortcut($0, global: true) }, [false, false, true, true, false, true, true, true])

// MARK: - Pins

equal(pinsRenaming(["A", "B"], "B", to: "C"), ["A", "C"])
equal(pinsRenaming(["A"], "B", to: "C"), ["A"])
equal(pinsToggling(["A"], "B"), ["A", "B"])
equal(pinsToggling(["A", "B"], "A"), ["B"])
// C's file is missing, so the switcher doesn't show it, and it stays after the others.
equal(pinsReordered(["A", "B", "C"], shown: ["B", "A"]), ["B", "A", "C"])
equal(pinsReordered(["A", "B"], shown: ["A", "A"]), nil)
equal(pinsReordered(["A", "B"], shown: ["A", "X"]), nil)
equal(pinnedFirst(["new", "B", "old", "A"], pins: ["A", "gone", "B"]), ["A", "B", "new", "old"])

// MARK: - NoteStore

inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    let name = try store.create()
    equal(name, "Untitled")
    store.edit("hello")
    store.flush()
    equal(try contents(store, "hello"), "hello") // Saving named the file after its first line.
    equal(try store.create(), "Untitled")
    equal(try store.create(), "Untitled 2")
    equal(Set(store.list().map(\.name)), ["hello", "Untitled", "Untitled 2"])
}

// The welcome note goes only into a notes folder that doesn't exist yet, named after its first line.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    store.addWelcomeNote("# Welcome\n\ntext")
    equal(store.list().map(\.name), ["Welcome"])
    equal(store.read("Welcome"), "# Welcome\n\ntext")
    try FileManager.default.removeItem(at: store.url("Welcome"))
    store.addWelcomeNote("# Welcome\n\ntext")
    equal(store.list().map(\.name), [String]())
}

// The file name follows the first line, stays unique, and stops following once renamed.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    var renames: [String] = []
    store.onRenamed = { renames.append("\($0) -> \($1)") }
    _ = try store.create()
    store.edit("# Shopping\nmilk")
    store.flush()
    equal(store.current, "Shopping")
    equal(try contents(store, "Shopping"), "# Shopping\nmilk")
    store.edit("Groceries\nmilk")
    store.flush()
    equal(store.current, "Groceries")
    equal(renames, ["Untitled -> Shopping", "Shopping -> Groceries"])

    _ = try store.create()
    store.edit("Groceries\neggs")
    store.flush()
    equal(store.current, "Groceries 2")

    equal(try store.rename("Groceries 2", to: "Weekly"), "Weekly")
    store.edit("Something else\neggs")
    store.flush()
    equal(store.current, "Weekly")
    equal(Set(store.list().map(\.name)), ["Groceries", "Weekly"])
}

// A file changed elsewhere is never overwritten; the text goes to a conflict copy.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    var renames: [(from: String, to: String)] = []
    store.onRenamed = { renames.append(($0, $1)) }
    _ = try store.create()
    store.edit("mine")
    store.flush()
    let name = try unwrapped(store.current)
    try Data("theirs!".utf8).write(to: store.url(name))
    store.edit("mine, again")
    store.flush()
    equal(try contents(store, name), "theirs!")
    guard let conflict = renames.last, conflict.from == name else { return fail("no conflict copy", #line) }
    check(conflict.to.hasPrefix("mine (conflict "), "conflict copy name: \(conflict.to)")
    equal(try contents(store, conflict.to), "mine, again")
    equal(store.current, conflict.to)
}

// A note whose name is as long as a name may be still gets its conflict copy.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    let line = String(repeating: "\u{3042}", count: 80)
    _ = try store.create()
    store.edit(line)
    store.flush()
    equal(store.current, line)
    try Data("theirs".utf8).write(to: store.url(line))
    store.edit(line + "\nmine")
    store.flush()
    check(!store.hasUnsavedChanges, "saved to a conflict copy")
    let copy = try unwrapped(store.current)
    check(copy.contains(" (conflict "), "the conflict copy's name: \(copy)")
    equal(try contents(store, copy), line + "\nmine")
    equal(try contents(store, line), "theirs")
}

// A name as long as a name may be, made of kana with voicing marks, still saves. Decomposed,
// "が" is "か" and a combining mark: 6 bytes, where the name counts 3. Saving doesn't trip on that.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    var status: String?
    store.onStatus = { status = $0 }
    let line = String(repeating: "が", count: 80)
    _ = try store.create()
    store.edit(line)
    store.flush()
    equal(store.current, line)
    store.edit(line + "\nmore")
    store.flush()
    check(!store.hasUnsavedChanges, "saved again: \(status ?? "no message")")
}

// A file deleted elsewhere is written again.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    let name = try store.create()
    try FileManager.default.removeItem(at: store.url(name))
    store.edit("still here")
    store.flush()
    equal(try contents(store, try unwrapped(store.current)), "still here")
}

// MARK: - History

/// The texts of a note's versions, newest first.
func kept(_ store: NoteStore, _ name: String) -> [String] {
    store.versions(of: name).map(\.text)
}

// The contents a save replaces are kept in the note's history folder.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    _ = try store.create()
    store.edit("v1")
    store.flush()  // The file was empty, so there is nothing to keep.
    check(!FileManager.default.fileExists(atPath: store.history.path), "no version of an empty note")
    store.edit("v1\nmore")
    store.flush()
    equal(kept(store, "v1"), ["v1"])
    store.edit("v1\nmore still")
    store.flush()  // Too soon after the last version.
    equal(kept(store, "v1"), ["v1"])
    // The last version is read from the folder, so it's still recent after a restart.
    let restarted = NoteStore(dataFolder: folder)
    restarted.open("v1")
    restarted.edit("v1\nafter a restart")
    restarted.flush()
    equal(kept(restarted, "v1"), ["v1"])
    restarted.versionInterval = 0
    restarted.edit("v1\nmore than ever")
    restarted.flush()
    equal(kept(restarted, "v1").count, 2)
}

// A note's history follows it when it follows its first line, and when the user renames it.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    store.versionInterval = 0
    _ = try store.create()
    store.edit("Plan")
    store.flush()
    store.edit("Plan\nsteps")
    store.flush()
    store.edit("Goals\nsteps")
    store.flush()
    equal(store.current, "Goals")
    equal(kept(store, "Goals").count, 2)
    equal(try store.rename("Goals", to: "Aims"), "Aims")
    equal(kept(store, "Aims").count, 2)
    equal(kept(store, "Goals"), [])
}

// The history of a note that's gone is moved aside when another note takes its name.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    store.versionInterval = 0
    let manager = FileManager.default
    _ = try store.create()
    store.edit("Todo")
    store.flush()
    store.edit("Todo\nold")
    store.flush()
    equal(kept(store, "Todo"), ["Todo"])
    try manager.removeItem(at: store.url("Todo"))  // Deleted in Finder, or trashed.
    _ = try store.create()
    store.edit("Todo")
    store.flush()  // The new note follows its first line to the name.
    equal(store.current, "Todo")
    equal(kept(store, "Todo"), [])
    let folders = try manager.contentsOfDirectory(atPath: store.history.path)
    check(folders.contains { $0.hasPrefix("Todo (old ") }, "the old history moved aside: \(folders)")

    // Renaming to a gone note's name moves its history aside too.
    store.edit("Todo\nnew")
    store.flush()
    equal(kept(store, "Todo"), ["Todo"])
    try manager.removeItem(at: store.url("Todo"))
    _ = try store.create()
    store.edit("Draft")
    store.flush()
    store.edit("Draft\nnew")
    store.flush()
    equal(try store.rename("Draft", to: "Todo"), "Todo")
    equal(kept(store, "Todo"), ["Draft"])
    // A change only in case keeps the note's own history.
    equal(try store.rename("Todo", to: "todo"), "todo")
    equal(kept(store, "todo"), ["Draft"])
}

// How long versions are kept is in the data folder's settings.json. A limit thins every history
// folder at once, and leaves files that aren't versions alone.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    equal(store.keepHistory, .forever)
    let gone = store.history.appendingPathComponent("Gone", isDirectory: true)
    try FileManager.default.createDirectory(at: gone, withIntermediateDirectories: true)
    let longAgo = Date().addingTimeInterval(-400 * 24 * 60 * 60)
    for (name, text) in [(versionName(longAgo), "long ago"), (versionName(Date()), "now"), ("notes", "mine")] {
        try Data(text.utf8).write(to: gone.appendingPathComponent(name + ".md"))
    }
    equal(kept(store, "Gone"), ["now", "long ago"])
    try store.setKeepHistory(.oneYear)
    equal(store.keepHistory, .oneYear)
    equal(kept(store, "Gone"), ["now"])
    let manager = FileManager.default
    check(manager.fileExists(atPath: gone.appendingPathComponent("notes.md").path), "not a version")
    check(manager.fileExists(atPath: folder.appendingPathComponent("settings.json").path), "settings.json")
    store.setFolder(folder.appendingPathComponent("Elsewhere"))
    equal(store.keepHistory, .forever)
}

// Edits made elsewhere are picked up, but never over unsaved text.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    let name = try store.create()
    equal(store.reloadIfChanged(), nil)
    try Data("from outside".utf8).write(to: store.url(name))
    equal(store.reloadIfChanged(), "from outside")
    equal(store.reloadIfChanged(), nil)
    store.edit("unsaved")
    try Data("outside again".utf8).write(to: store.url(name))
    equal(store.reloadIfChanged(), nil)
    equal(store.text, "unsaved")
}

// A file whose date changed but whose text didn't, as after `touch`, hasn't changed: nothing is
// read again, and the next save overwrites it rather than making a conflict copy.
inFolder { folder in
    let manager = FileManager.default
    let store = NoteStore(dataFolder: folder)
    var renames: [String] = []
    store.onRenamed = { renames.append("\($0) -> \($1)") }
    _ = try store.create()
    store.edit("Plan\nmine")
    store.flush()
    let path = store.url("Plan").path
    try Data("Plan\nmine".utf8).write(to: store.url("Plan"))
    try manager.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: path)
    store.edit("Plan\nmine, again")
    store.flush()
    equal(try contents(store, "Plan"), "Plan\nmine, again")
    try manager.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 120)], ofItemAtPath: path)
    equal(store.reloadIfChanged(), nil)
    equal(renames, ["Untitled -> Plan"])
    equal(store.list().map(\.name), ["Plan"])
}

// Saving is still possible after a failed write, and the text stays unsaved until then.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    var states: [SaveState] = []
    store.onSaveState = { states.append($0) }
    _ = try store.create()
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: store.folder.path)
    store.edit("kept")
    store.flush()
    check(store.hasUnsavedChanges, "unsaved after a failed write")
    var messages = 0
    store.onStatus = { if $0 != nil { messages += 1 } }
    store.flush()
    equal(messages, 0)  // Failing again the same way isn't said again.
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: store.folder.path)
    store.flush()
    check(!store.hasUnsavedChanges, "saved once writing works again")
    equal(try contents(store, try unwrapped(store.current)), "kept")
    equal(states, [.editing, .failed, .saved])
}

// A note that can't be saved stays open: another isn't opened or created, and it isn't trashed.
inFolder { folder in
    let manager = FileManager.default
    let store = NoteStore(dataFolder: folder)
    var status: String?
    store.onStatus = { status = $0 }
    let other = try store.create()
    let name = try store.create()
    let notes = store.folder.path
    try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: notes)
    defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: notes) }
    store.edit("unsaved")
    equal(store.open(other), nil)
    throwsError(NoteStoreError.unsaved) { try store.create() }
    throwsError(NoteStoreError.unsaved) { try store.trash(name) }
    equal(store.current, name)
    equal(store.text, "unsaved")
    check(store.hasUnsavedChanges, "still unsaved")
    check(status?.contains("stays open") == true, "the footer says why: \(status ?? "nothing")")
    try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: notes)
    equal(store.open(other), "")
    equal(try contents(store, "unsaved"), "unsaved")
}

// A note that can't be saved in the old data folder stays open, and is saved in the new one.
inFolder { folder in
    let manager = FileManager.default
    let store = NoteStore(dataFolder: folder.appendingPathComponent("old"))
    _ = try store.create()
    let notes = store.folder.path
    try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: notes)
    defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: notes) }
    store.edit("mine")
    store.setFolder(folder.appendingPathComponent("new"))
    check(!store.hasUnsavedChanges, "saved in the new folder")
    equal(store.current, "mine")
    equal(try contents(store, "mine"), "mine")
}

// A note of the same name in the new folder is another note: the text goes to a conflict copy.
inFolder { folder in
    let manager = FileManager.default
    let store = NoteStore(dataFolder: folder.appendingPathComponent("old"))
    let name = try store.create()
    let notes = store.folder.path
    let new = folder.appendingPathComponent("new")
    try manager.createDirectory(at: new.appendingPathComponent("Notes"), withIntermediateDirectories: true)
    try Data("theirs".utf8).write(to: new.appendingPathComponent("Notes/\(name).md"))
    try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: notes)
    defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: notes) }
    store.edit("mine")
    store.setFolder(new)
    let current = try unwrapped(store.current)
    check(current.hasPrefix("\(name) (conflict "), "a conflict copy: \(current)")
    equal(try contents(store, current), "mine")
    equal(try contents(store, name), "theirs")
}

inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    let first = try store.create()
    let second = try store.create()
    throwsError(NoteStoreError.exists) { try store.rename(first, to: second) }
    throwsError(NoteStoreError.invalidName) { try store.rename(first, to: "a/b") }
    equal(try store.rename(first, to: " Plan "), "Plan")
    equal(try store.rename("Plan", to: "plan"), "plan")  // A case-only change.
    equal(try store.rename(second, to: "Current"), "Current")
    equal(store.current, "Current")
    equal(Set(store.list().map(\.name)), ["plan", "Current"])
}

// Subfolders, other extensions, hidden files and links are not notes.
inFolder { folder in
    let manager = FileManager.default
    let store = NoteStore(dataFolder: folder)
    let notes = store.folder
    try manager.createDirectory(at: notes.appendingPathComponent("sub"), withIntermediateDirectories: true)
    for name in ["a.md", "b.txt", ".hidden.md", "sub/c.md"] {
        try Data().write(to: notes.appendingPathComponent(name))
    }
    try manager.createSymbolicLink(
        at: notes.appendingPathComponent("link.md"), withDestinationURL: notes.appendingPathComponent("a.md"))
    equal(store.list().map(\.name), ["a"])
}

// Text that isn't UTF-8 is not opened, and the footer says why.
inFolder { folder in
    let store = NoteStore(dataFolder: folder)
    var status: String?
    store.onStatus = { status = $0 }
    try FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
    try Data([0xFF, 0xFE, 0xFD]).write(to: store.url("bad"))
    equal(store.open("bad"), nil)
    equal(store.current, nil)
    check(status != nil, "a status message")
}

if failures > 0 {
    print("\(failures) check(s) failed")
    exit(1)
}
print("All checks passed")
