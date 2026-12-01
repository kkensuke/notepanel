# notepanel: design

English | [日本語](design.ja.md)

- Version: v0.4 (2026-11-07)
- Status: revised after the second round of checks on a Mac
- Changes from v0.3: The panel's height no longer adjusts itself, and the panel keeps its size
  unless the user changes it (§5.2). The note's name can again be changed in the title bar, where it
  stays centered, and renaming in the switcher is dropped. The toolbar is compact, with less space
  above and below (§5.2). The interface size is chosen from a menu in pt, with a default of 15 pt
  (§5.8). The switcher's rows no longer show dates, and always show the pin and trash buttons, so
  that their height stays the same. Pinning is added (§5.4). Shortcuts in the panel cycle through
  the notes (§5.8). §8 J has the list.
- Changes from v0.2: A file's name follows the first line of its text (§5.3). The contents before an
  overwrite are kept as a backup, and quitting with text that can't be saved asks first (§5.7). The
  title bar is a toolbar, with the title in the middle and no longer editable (§5.2). ⌘+ / ⌘− / ⌘0
  change the text size. A setting for the size of everything but the editor is added, and the
  setting for the maximum height is dropped (§5.8). The switcher's rows get rename and trash
  buttons, and moving a note to the Trash asks first (§5.4). §8 I has the list.
- Changes from v0.1: Which of the optional features of §8 to adopt, where notes are kept, the
  default hot key and the app's name were decided. Settings get a window of their own (G2), and
  editing settings.json directly (G1) was dropped.

## 1. Purpose and scope

notepanel is a floating notepad for macOS. It combines the way tinycast Notes is called up, its
window and its handling of files with the editing of Heynote (CodeMirror 6). It is an app separate
from tinycast, and doesn't share its notes folder.

- Purpose: call it up with a hot key, write with the same keys as VS Code, and hide it to be back in
  the app that was in use.
- Out of scope: live rendering of Markdown (a display that hides the marks), sync, multiple windows,
  blocks, calculation, AI and images.

## 2. Existing tools

No tool was found that has the strengths of both.

Table 1: Existing tools that come close, and where they don't meet the requirements

| Tool | Structure | Where it doesn't fit |
|---|---|---|
| Stik | Tauri + CodeMirror 6, one .md per note, global shortcuts | It has 14 areas of features, including voice, AI and git sync, which is far from minimal. Nothing says whether it shows over full-screen apps |
| Jotdown | Swift + WKWebView + CodeMirror 6 | Sticky notes (a borderless window for each note). The notes themselves are saved as JSON, and the .md files are copies |
| Markraft | Rust (GPUI), one .md per note | A formatted display in the style of Typora, not editing in the style of VS Code |
| Heynote | Electron + CodeMirror 6 | It uses a regular NSWindow, so showing over full-screen apps is unreliable. Notes are saved as .txt with separator lines |
| tinycast | Swift + NSTextView | Its editing is unsatisfying (undo while the key is held, ⌘⌫, ⌘←) |

Jotdown shows that the structure of this design, a native part in Swift combined with CodeMirror 6
in a WKWebView, works in practice.

## 3. Principles

Following ponytail's instructions, means are chosen in this order.

1. No feature is built that wasn't asked for. Only the features that §8 marks as adopted are built.
2. Use what macOS provides: NSPanel, WKWebView, Carbon's `RegisterEventHotKey`, `NSStatusItem`,
   `FileManager`, `UserDefaults`, `SMAppService`.
3. The only outside dependencies are CodeMirror 6 and KaTeX (both MIT). CodeMirror 6 is bundled into
   one file by esbuild at build time, and KaTeX's distributed files are copied to `web/katex/`. Both
   are kept in the repository. The Swift side has no dependencies.
4. The code is written anew. Only the design of tinycast (AGPL-3.0) is drawn on, and none of its
   code is copied.
5. The app's UI and the code (comments and test data included) are in English. The design docs
   (`docs/`) are kept in Japanese (`*.ja.md`) and in English (`*.md`), with the same contents.

### 3.1 Why Swift with WKWebView

- A non-activating panel (`.nonactivatingPanel`) and running as an accessory app are available as
  they are in the native API. The panel can show over full-screen apps under the same conditions as
  tinycast's notes window.
- WKWebView comes with the OS, so no Chromium is bundled.
- The editor is CodeMirror 6, as in Heynote. CodeMirror 6's standard keymap is almost the same as
  the key bindings Heynote uses on macOS (§6).

### 3.2 Expected size

| Part | Expected lines |
|---|---|
| Swift (the native part, including the settings window) | About 900 |
| JavaScript (the editor and the switcher) | About 300 |
| HTML and CSS | About 100 |

This was the first estimate. Now (2026-12-01), with features added, there are about 3300 lines of
Swift, not counting `NotepanelChecks`, and about 1900 lines of JavaScript in `editor/src`.

CodeMirror 6 with Markdown highlighting (lang-markdown), minified by esbuild, comes to about 535 KB
(about 183 KB gzipped). It is read only once, from the local disk, so it isn't expected to affect
how fast the panel comes up. `web/editor.js` now (2026-12-01), with the app's own code included, is
about 571 KB (about 196 KB gzipped).

KaTeX isn't included in `editor.js`. Its script is 273 KB, its styles are 25 KB, and its 20 woff2
fonts are 260 KB together. They are loaded when a note first shows math (§5.5).

## 4. Structure

Figure 1: The parts and the flow of messages

```
┌──────────────────────────────── notepanel.app (LSUIElement) ────────────────────────────────┐
│                                                                                             │
│  HotKeys ──toggle/create/search──▶ PanelController ◀──click── StatusItem                    │
│  (RegisterEventHotKey)              │  show, hide, return the focus, actions on notes       │
│                                     ▼                                                       │
│                              NotePanel (the panel and the switcher's window)                │
│                               │ first stage of key routing (the app's commands, ⌘X/C/V)     │
│                               ▼                                                             │
│  NoteStore ◀──JSON messages──▶ EditorBridge ──▶ WKWebView (the note's and the switcher's)   │
│  (reads and writes .md, autosave,                └─ editor.js (CodeMirror 6, the switcher)  │
│   detects conflicts)                                                                        │
│  Prefs / SettingsWindow (UserDefaults, the settings window)                                 │
└─────────────────────────────────────────────────────────────────────────────────────────────┘
```

Table 2: What each part is responsible for

| Part | File | Responsibility |
|---|---|---|
| `AppDelegate` | `App.swift` | Launching, the accessory policy, the menu bar icon, applying settings |
| `NotePanel` | `NotePanel.swift` | A subclass of NSPanel. The first stage of key input (§5.6). Used for both the panel and the switcher's window |
| `PanelController` | `PanelController.swift` | Showing, hiding and toggling; returning the focus; actions on notes (open, new, cycle, rename, confirm moving to the Trash, pin); handling the messages from the two pages and passing them on; applying settings |
| `SwitcherWindow` | `SwitcherWindow.swift` | The switcher's window: placing it at the panel's left, its width and height, and moving the panel when there is no room at the display's left edge |
| `TitleBar` | `TitleBar.swift`, `TitleBarViews.swift` | The toolbar (the list, New Note and Open Folder buttons), showing and changing the note's name, and the save icon |
| `Backdrop` | `Backdrop.swift` | The glass and the scrim under the page, and the background's opacity |
| `PanelPlacement` | `PanelPlacement.swift` | ⌃⌘M, the default place and size for each display, and the text size |
| `HotKeys` | `HotKeys.swift` | A thin wrapper around `RegisterEventHotKey`. It needs no Accessibility permission |
| `EditorBridge` | `EditorBridge.swift` | Creating the WKWebView, and sending and receiving JSON messages. There is one each for the note's page and the switcher's page |
| `Prefs` | `Prefs.swift` | The keys and defaults in `UserDefaults`, reading and writing them, and shortcuts (`Shortcut`) |
| Settings window | `Settings.swift`, `ShortcutRecorder.swift` | The settings window in SwiftUI, and recording shortcuts |
| `KeysWindow` | `KeysWindow.swift` | The list of keys |
| `welcomeNote` | `WelcomeNote.swift` | The text of the welcome note that is placed on the first launch (§5.3) |
| `NoteStore` | `NotepanelCore/NoteStore.swift` | Listing, reading, saving, creating, renaming and trashing notes; autosave; detecting outside changes and conflicts |
| Pure functions | `NotepanelCore/Logic.swift` | The name from the first line, whether a name follows it, naming `Untitled N`, validating names, names for conflict copies, where ⌃⌘M puts the panel and whether it goes back, the modifier keys a shortcut may use, version names and thinning, and the list of pins |
| Editor | `editor/src/` | `main.js` (passes the messages from Swift to each part), `editor.js` (the setup of CodeMirror 6, keeping each note's state, the search's marks, the character count, the final handling of Esc), `switcher.js` (the switcher; the same page is loaded in the switcher's window), `history.js` (the history view), `footer.js` (the footer's size), `dom.js` (the elements and buttons the parts share), `math.js` (the math popup, loading KaTeX), `physics.js` (macros given to KaTeX that give the same results as LaTeX's physics package), `logic.js` (pure functions) |

`NotepanelCore` is a library that depends only on Foundation and CoreGraphics, so that
`NotepanelChecks` can check it.

## 5. Behavior

### 5.1 Showing and hiding

- The hot key (⌃⌘N by default) shows and hides the panel. While the panel is showing, the hot key
  hides it even if another app has the focus. The hot keys for a new note and for searching aren't
  assigned by default.
- The menu bar icon shows by default and can be hidden in Settings. A click on it opens a menu:
  "Show Notes", "New Note", "Search Notes", "Settings…", "Keyboard Shortcuts", "Open History
  Folder", "notepanel on GitHub" and "Quit notepanel". The panel is usually shown with the hot key,
  so a click opens the menu instead of toggling the panel. The menu is made once at launch and set
  as `statusItem.menu`. So the menu opens as soon as the mouse button goes down, and an item can be
  chosen by dragging with the button held. "Show Notes" shows the panel, or gives it the focus if it
  is already showing. The hot key can be changed in Settings, so this item shows no key. "notepanel
  on GitHub" opens the repository's page. An item whose action has a key in the panel shows that key
  at its right. While the icon is hidden, Settings opens with ⌘, in the panel, or by opening the app
  again (from Finder or Spotlight). ⌘Q quits in the panel, the settings window and the list of keys.
- When the panel or the switcher's window takes the keys (`windowDidBecomeKey`), the app is made
  active. Window managers such as Rectangle move the focused window of the active app. So if the app
  stayed inactive, they would move the window of the app underneath, not the panel. The app is made
  active with `NSApp.activate(ignoringOtherApps: true)`, not with `NSApp.activate()`: for a menu bar
  app, `NSApp.activate()` is reported not to bring the window forward while another app is in use
  ([Apple Developer Forums](https://developer.apple.com/forums/thread/836619)). If macOS turns the
  activation down, the panel takes the keys with the app still inactive.
- Right before the app is made active, the frontmost app is noted. It is noted again not only when
  the panel is shown but also when the panel is clicked after another app has been used. When the
  panel hides, the focus goes back to the noted app if notepanel or the noted app is frontmost. If
  the user has moved on to another app, nothing is done (as in tinycast). When the panel is shown
  from the settings window or the list of keys, nothing is noted, and hiding the panel leaves the
  focus in that window.
- The panel is set up as tinycast's is: `.nonactivatingPanel`, `isFloatingPanel = true`,
  `hidesOnDeactivate = false`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`,
  `level = .floating`.
- Showing and hiding aren't animated (`animationBehavior = .none` for the panel and the settings
  window). Hiding takes the panel away first and saves afterwards. The hot key acts when the key
  goes down, not when it comes up.

### 5.2 The window

- The size doesn't change unless the user changes it. Opening a note or typing doesn't stretch or
  shrink the panel to fit the contents (the automatic adjustment of v0.3 and before was dropped). A
  long note scrolls. The size the first time the panel opens is 480 × 360 pt.
- The place and size are remembered with `setFrameAutosaveName`.
- A window manager asks the app for its focused window (`AXFocusedWindow` in the accessibility API)
  and moves the window it gets. While the switcher's window has the keys, the app answers with its
  parent, the panel (`Application.accessibilityFocusedWindow`). If it answered with the switcher's
  window, only the switcher would move, away from the panel. The switcher's window is the panel's
  child window, so it moves with the panel. When the panel's size changes, `windowDidResize` places
  it again. While VoiceOver is in use, the app answers with the window that really has the keys, so
  that the place VoiceOver reads doesn't change.
- The panel tells the accessibility API that it is a floating window (an `AXSubrole` of
  `AXFloatingWindow`), with `setAccessibilitySubrole`. On a Mac, Rectangle only moved the panel and
  didn't resize it. The windows Rectangle doesn't resize are those whose size can't be set and
  system dialogs (`AXSystemDialog`), as `WindowManager.planMove` in Rectangle shows. The panel can
  be resized, so the cause was judged to be that a non-activating panel is a system dialog by
  default. The panel doesn't say that it is a standard window (`AXStandardWindow`), because a tool
  that tiles windows might then tile the panel too, which floats over the other windows. The subrole
  of the switcher's window isn't changed.
- ⌃⌘M moves the panel to its default place and size. Each display has its own default, and the
  default of the display with the mouse pointer is used. So ⌃⌘M also brings a panel that is on
  another display to the display in use. The default is the place and size set in Settings. With
  none set, the panel gets the size it first opens with, in the middle of that display's visible
  area (without the menu bar and the Dock). The move also sets the note's text size to that
  display's default. The default text size is the one set in Settings along with the place and size,
  or 14 pt with none set. Pressed again right after the move, before the panel is moved or resized,
  ⌃⌘M puts the panel back at the place, size and text size it had. It can also bring back a panel
  that has ended up off the screen.
- The default text size is set with "Use Current", like the place and size. The size last used at
  the default place doesn't become the default by itself. If it did, a passing ⌘+ at the default
  place would change the default, and bringing the panel back from off the screen would give a
  different result each time. The text size that suits the panel goes with the panel's size and
  differs between displays, so it is kept for each display along with the place and size.
- ⌘0 also sets the note's text size to the default text size, so that ⌃⌘M and ⌘0 don't have
  different defaults (VS Code's ⌘0 also goes back to the text size the user set). ⌃⌘M moves the
  panel to the display with the pointer, so it uses that display's default. ⌘0 doesn't move the
  panel, so it uses the default of the display the panel is on (the one most of it overlaps).
- What ⌃⌘M goes back to (the frame and text size before the move, and the frame it moved the panel
  to) is saved as JSON under `beforeDefault` in `UserDefaults`, so that going back works after the
  app quits too. Otherwise, quitting at the default place would leave no way back to the earlier
  size and text size at the next launch. It is cleared once the panel has gone back. It isn't
  cleared when the panel is moved, and is overwritten the next time ⌃⌘M moves the panel. Displays
  and frames belong to one Mac, so this isn't kept in the data folder, which several Macs may share.
- Whether the panel is still where ⌃⌘M put it is compared ignoring differences of less than 1 pt
  (`isSameFrame`), because the frame restored at launch from what `setFrameAutosaveName` saved may
  be rounded. If the frame from before the move overlaps no display (as after that display is
  unplugged), the panel doesn't go back, and moves to the default.
- Displays are told apart by UUID (`CGDisplayCreateUUIDFromDisplayID`). The display's ID
  (`CGDirectDisplayID`) isn't used, because it can change when the display is connected again. A
  mirrored display goes by the UUID of the display it mirrors (`CGDisplayMirrorsDisplay`). Two
  monitors of the same model that return the same EDID have the same UUID, and share a default.
- A place that was set is saved relative to the display's bottom-left corner. So the panel goes to
  the same spot on that display even after the displays are rearranged. If a change of resolution
  leaves the frame sticking out of the display, it is moved to fit inside. If it is larger than the
  display, the standard place and size are used (`placeOnDisplay`).
- The title bar is an `NSToolbar` (`.unifiedCompact`). The note's name is in the middle
  (`centeredItemIdentifiers`), the list button at the left, and two buttons at the right (New Note
  and Open Folder). The list button is at the left because the switcher comes up at the note's left
  (§5.4). The two buttons at the right sit in an `NSStackView` with 12 pt between them, as one
  toolbar item with `isBordered` false. The list button is another toolbar item made the same way.
  This is because in the new design of macOS 26 and later, the toolbar spaces each item on the
  assumption that it has glass, which spreads the buttons wider than up to macOS 15. A button also
  takes clicks around its icon (6 pt at the left and right, 4 pt above and below).
  `alignmentRectInsets` makes the button's frame larger than its alignment rect, so the icons keep
  their places and spacing. The 6 pt at the left and right is half the spacing between the buttons,
  so neighbors' areas neither overlap nor leave a gap. The parts of a frame that stick out of the
  row of buttons (outside both ends, and above and below) are passed to the button by the row's
  `hitTest`. As a toolbar, the title bar gets its height from the size of the text and the buttons,
  and the traffic lights are centered vertically too. The compact style keeps the space above and
  below small.
- The note's name is at the interface text size (§5.8, 15 pt by default), and the buttons' icons are
  1 pt larger.
- The note's name is at most 360 pt wide, and also leaves room for the buttons on both sides. The
  left side has the traffic lights and the list button, so the width of the wider of the two sides
  is left free on both. A long name ends in "…", and doesn't push the buttons into the toolbar's
  overflow menu. When the panel's width changes, the name's width is worked out again. During a drag
  it is also worked out before the change (`windowWillResize`), for the new width. Worked out only
  afterwards, a long name would leave the buttons no room for a moment when the panel shrinks fast,
  and they would start to move into the overflow menu.
- The save icon is left of the note's name. It is a dashed circle (`circle.dashed`) while there are
  unsaved changes, a checked circle (`checkmark.circle`) once they are saved, and a red warning
  (`exclamationmark.triangle`) if saving failed (§5.7). Only the form of the same circle changes, so
  that each save doesn't catch the eye. The two circles are in a fainter color than the name
  (`secondaryLabelColor`). The icon is as wide as the interface text size whatever the symbol, so
  that the name doesn't move when the symbol changes. The icon and the name are one toolbar item, in
  the middle. In the new design of macOS 26 and later a toolbar item is put on glass automatically,
  which makes the name look like a button, so this item has `isBordered` false to take the glass
  away. Even when the name is short and its field is wider than the text, the icon is 5 pt from the
  text.
- The save icon is also the button that opens and closes the history view (`HistoryButton`;
  `docs/history.md` §5.5). No toolbar button is added for it, so that the name's width doesn't
  shrink. The name leaves the width of the row of buttons free on both sides (above), so one more
  button would take two buttons' width from the name. Also, the history is about the open note only,
  so next to the note's name it is clearer what it applies to than among the buttons at the right,
  which deal with the notes as a whole.
  - Under the pointer, the symbol turns into a clock (`clock.arrow.circlepath`) on a background with
    round corners. The tooltip gives the save state and the shortcut, as in "Saved · Show History
    (⌘Y)". While saving has failed, the symbol doesn't change, so that the warning isn't hidden. A
    click opens the view.
  - While the history view is open, the clock and its background are in the accent color, and the
    tooltip is "Close History (⌘Y)". The view can close within JS alone, as with Esc, so JS reports
    its opening and closing with `historyShown` (§5.9). When the page is loaded again, the view is
    taken as closed.
  - Like the toolbar buttons, it also takes clicks within 4 pt around the icon
    (`alignmentRectInsets`). The 4 pt at the right is less than the 5 pt to the text, so it doesn't
    take clicks on the note's name (which rename the note). The 4 pt at the left is kept inside the
    item, and is also subtracted when the name's width is worked out.
  - The icon lies over the name's field. With a short name the field extends under the icon, so if
    the field were on top, a click on the icon would rename the note.
  - When the panel hides, the pointer is taken to have left the icon, because nothing reports that
    the pointer has left when the panel goes away.
- A click on the note's name makes it editable. Enter, or moving the focus away, renames the note,
  and Esc puts the name back. ⌘P, ⌘Y or ⌘Q pressed while typing also gives the note the typed name
  first, and then goes on with its own action. A name that can't be used, or that another note has,
  goes back to the old name, and the footer says so. A name given here is the user's own, so from
  then on the file name doesn't follow the first line (§5.3).
- Colors follow the light and dark appearance of the OS (CSS system colors and `color-scheme`).

### 5.3 Notes and files

- What Settings chooses is the data folder (`~/Library/Application Support/notepanel` by default),
  and the notes are kept in `Notes` inside it (the notes folder). The data folder also holds the
  notes' history (`History`) and `settings.json` (`docs/history.md` §5.1). With the data folder in a
  cloud folder, the notes and the history sync together.
- One note is one `.md` file. The file's name is the note's name, so the name the app shows and the
  file name are always the same. No metadata, database or hidden file is made.
- Only the `.md` files directly inside the notes folder are notes. Subfolders, hidden files and
  symbolic links are ignored.
- New notes are named `Untitled.md`, `Untitled 2.md` and so on.
- The file name follows the first line of the text. On each save, the name is made from the first
  non-empty line, with its Markdown marks removed, `/` and `:` replaced by `-`, any leading `.`
  removed, and cut to 80 characters, and the file is renamed to it.
  - If a note of that name exists, a number is added: `name 2`, `name 3` and so on. Names never
    clash: names in a file system are unique, and none of renaming, creating and saving to a
    conflict copy replaces an existing file.
  - The name follows only while it is `Untitled` (numbered or not) or the name made from the first
    line of the text last saved (numbered or not). Once the user gives the note another name, it
    stops following. A file brought in from outside isn't renamed either, unless its name matches
    its first line. Whether a name follows isn't recorded in the file; it is decided each time from
    the name and the text.
  - If renaming fails, the text is already saved, and only the name stays as it was.
- Notes are listed most recently modified first.
- One note is always open. If the folder is empty, `Untitled.md` is created.
- The first launch opens a welcome note, `Welcome to notepanel.md`. It lets the user try the basic
  formatting (tasks, bold, italic, strikethrough, code, links, code blocks, math) and lists the main
  keys. It is placed at launch if the data folder has no `Notes` (`NoteStore.addWelcomeNote`; the
  text is in `WelcomeNote.swift`). A data folder that has been used before gets none, even if it
  holds no notes, so that a note that was deleted doesn't come back.
- Names that can't be used: an empty name, a name that starts with `.`, a name that contains `/` or
  `:`, and a name longer than 240 bytes. A change of case alone is allowed.
  - The limit of 240 bytes (UTF-8) is set in one place (`nameLimit`). It is the 255 bytes a file
    name can have, less `.md` and the number that a taken name gets.
  - A name that is made by adding a date and time, such as a conflict copy's (§5.7) or that of a
    history folder set aside, has the end of the original name cut so that the whole fits this limit
    (`fitted`). Without the cut, the conflict copy of a note with a long name couldn't be created,
    and the text couldn't be saved.
- Deleting moves the note to the Trash with `FileManager.trashItem`. To guard against mistakes, it
  asks first (an `NSAlert` sheet; the default button is "Move to Trash", and Esc cancels). The
  history stays as it is (`docs/history.md` §5.4).

### 5.4 The switcher

- ⌘P or ⌘F brings it up outside the panel at its left, in a window of its own (a child window of the
  panel). The panel and the title bar don't change. It is made in HTML: the same page as the note's
  is loaded in another WKWebView. Its keys are handled entirely within that WKWebView. The two pages
  talk through Swift.
- With nothing typed, it lists the notes by when they were modified. With text typed, it finds the
  notes that have every search term, the terms being split at whitespace. Names are matched fuzzily
  (the characters need only be there in order) and text by substring, without regard to case or to
  full-width and half-width forms. The note that was open when the switcher opened comes first, and
  of the rest, notes matched by name come first. Each note found is shown as a heading with its
  name, over all the lines of its text that contain a search term. At most 200 notes are shown.
  `docs/switcher.md` has the details of the search, the list, showing notes and the search history.
- Opened with ⌘P, it has the focus in the list; opened with ⌘F, in the search field. In the list,
  selecting a row with ↑↓ or a click shows that row's note beside the switcher. While searching, the
  rows that can be selected are the lines of text, and the headings with the notes' names are
  skipped. Selecting a line of text selects the match, puts it in the middle of the view, and marks
  the matches in the note. Enter or Esc closes the switcher with the note in sight left open. In the
  search field, Enter goes to the first row of the list, and ↑↓ go through earlier searches. ⌘⌫
  moves a note to the Trash (after asking). When the search hot key or the menu has brought up a
  hidden panel, Esc hides the panel too. Renaming is done in the title bar.
- With nothing typed, each row always shows the note's name and the pin and trash buttons. While
  searching, the buttons don't show, so that the row's width goes to the line of text. Dates aren't
  shown. The buttons don't come and go, so the rows keep their height as the mouse moves. The row
  under the pointer gets a background about half as strong as the selected row's.
- Pinned notes come first in the list (among themselves, in the order the user gave them), and are
  shown by a filled pin icon. A newly pinned note goes last among them. With the search field empty,
  they are reordered by dragging the key label (⌘1 and so on) or with ⌥↑ / ⌥↓. While searching,
  notes are in the order of their matches, and aren't reordered. ⌘1 to ⌘9 open the first to ninth
  pinned note. That key is shown faintly at the left of the pin in the pinned note's row. Pins are
  recorded in `UserDefaults` for each notes folder. They follow a note when its name changes, and
  are removed when it is moved to the Trash. Nothing is written in the notes folder.
- While a Japanese input method is composing, Enter, Esc and the arrow keys don't act on the
  switcher.
- For searching the text, the text of every note is passed to JS in one go when the switcher opens.

  `// shortcut: sends the text of every note at once. Switch to searching on the Swift side once the total reaches tens of MB`

- Before the switcher opens, the name being typed is committed and the note is saved
  (`PanelController.save`). The list is made from the files, so unless the save and the rename that
  follows the first line are done first, the open note is listed under its old name. The same is
  done before the history view opens and before quitting.
- The history view, which ⌘Y or the save icon (§5.2) opens, covers the whole panel. The switcher is
  outside the panel, so both can be open at once (`docs/switcher.md` §4.1). ⌃Tab and ⌃⌘M also work
  with the switcher open.
- A message in the footer closes the history view. The history view covers the footer, so the
  message couldn't be seen with it open. The switcher is beside the note and doesn't cover the
  footer, so it doesn't close.

### 5.5 Editing

CodeMirror 6 gets the following extensions.

- Keymaps: `defaultKeymap` (which includes `standardKeymap`), `historyKeymap`, ⌘D
  (`selectNextOccurrence`) and ⇧⌘L (`selectSelectionMatches`), and `indentWithTab`. CodeMirror's
  `searchKeymap` isn't included, because searching is done in the switcher (§5.4). Ahead of these
  come ⌘L (`selectLine`), ⇧⌘Enter (insert a line above), the keys for formatting marks (⌘B, ⌘I, ⇧⌘X,
  ⌘E and ⌘K; Table 5), and ⌘←, ⇧⌘←, Home and ⌘⌫ (below). ⌘I comes ahead of its default binding
  (`selectParentSyntax`, which selects the enclosing syntax node), so that italic wins.
- `history()`, `drawSelection()`, `dropCursor()`, `highlightSpecialChars()`,
  `EditorState.allowMultipleSelections`
- `EditorView.clickAddsSelectionRange`: ⌥-click adds a cursor (as in VS Code; CodeMirror's default
  is ⌘-click)
- `rectangularSelection`: ⇧⌥-drag selects a rectangle (as in VS Code; CodeMirror's default is
  ⌥-drag)
- `highlightSelectionMatches()`, `EditorView.lineWrapping`
- When a list item or a quote wraps, its rows from the second on start where its text starts (after
  `- `, `  1. `, `- [ ] `, `> `, `> - ` and the like). This tells them apart from a new item, which
  starts at a line break. For each line in sight, the width of its markers is counted
  (`hangIndent`), and a line decoration gives the line a `text-indent` of that width (negative) and
  a left padding. Paragraphs of plain text and headings wrap from the left edge. `- ` and `> `
  inside a ` ``` ` block are code, so those lines wrap from the left edge like ordinary lines.
  Whether a line is in code is found with the Markdown parser, so the decorations are also made
  again when the parser has parsed further.
- ⌘← (and Home) goes first to the start of the wrapped row, and then to the start of the text. The
  start of the text is after the indentation, the list and quote markers and a heading's `#`
  (`textStart`). Pressed again at the start of the text, it goes to the start of the line, and
  pressed at the start of the line, back to the start of the text. In a nested item too, it stops
  only at these two places, and never before the marker. This is because the indentation can be
  changed from anywhere in the line with Tab and ⇧Tab, and a marker can be removed with ⌫ at the
  start of the text. CodeMirror's default (`cursorLineBoundaryBackward`) skips only the indentation,
  and in a list item goes to before `- `. Inside a ` ``` ` block, only the indentation is skipped,
  not the markers.
- ⇧⌘← selects to where ⌘← goes. ⌘⌫ deletes to where ⌘← goes. So pressed partway through an item, it
  deletes only the text and leaves the marker, and pressed again, it deletes the marker and the
  indentation. At the start of a line it deletes the line break before it, so holding it goes on
  deleting across empty lines.
- ⌃A keeps CodeMirror's default (`cursorLineStart`), and goes to the start of the line in one press.
- A URL has no spaces, so the browser treats it as one word. Left alone, a URL that doesn't fit in
  the rest of a line would go to the next line whole, leaving `- ` alone on its line. To avoid this,
  URLs alone (`tags.url`) get `word-break: break-all`, so that they fill the line to its end before
  wrapping. Plain text and the text of `[text](url)` wrap at spaces.
- `markdown({ base: markdownLanguage })`: highlighting that includes GFM (strikethrough, task
  lists), continuing lists on Enter, and making a link by pasting a URL over selected text
- ⌘-click opens a link. Links are `[text](url)` and URLs that start with `http://`, `https://` or
  `mailto:`. The Swift side also checks the scheme before opening one.
  - `(` and `)` in a URL are part of it only as a pair (`…/Fish_(food)`). The `)` that closes a
    Markdown link, or one that closes parentheses in a sentence, isn't part of it.
  - A bare URL ends before a space, `< > ( ) [ ]`, `"` or `` ` ``. It also ends before full-width
    brackets and punctuation (`（）「」『』【】、。`), because in Japanese text these come right
    after a URL, as in "（https://example.com/a）を参照". Other Japanese characters can be part of a
    URL, so they don't end one.
  - Links are found from the characters of the line (`linkAt`), not by following the Markdown
    parser. The parser doesn't read a URL as a link inside a ` ``` ` block, or in a line indented by
    four or more characters after a blank line, so following it would leave those links unopenable.
- A click on a task's `[ ]` or `[x]` swaps `[x]` and `[ ]` (`toggleTask`). The box isn't drawn as a
  checkbox; it stays as text (so this isn't the live rendering that §1 puts out of scope). Only what
  the Markdown parser reads as a task counts, so a `[ ]` in a code block, or in a line that isn't a
  list item, doesn't change. The parser's `TaskMarker` (`tags.atom`) gets the class `cm-taskBox`,
  which shows a background under the pointer. The cursor doesn't move, and ⌘Z undoes the click.
- Pointing at a link (the same links as for ⌘-click) at once shows two buttons, Open and Copy, in
  that order from the left (`hoverTooltip`). The delay is given as 1 ms, because 0 is taken as the
  default of 300 ms. Open does what ⌘-click does. Copy sends the URL to Swift with `copy`, and Swift
  writes it to the clipboard as plain text. The Copy button that was pressed turns into ✓ for 1.5
  seconds.
- The buttons show over the first characters of the URL (`https:`), on the link's own row. Their
  height goes by the note's text size, and fits in one row. If they showed on the row above the
  link, the pointer would pass over a link in that row on its way to the buttons, and the buttons
  would change to that link's, because CodeMirror closes the buttons as soon as the pointer is off
  both the link and the buttons. Over the link itself, the pointer reaches the buttons without
  leaving the link, and no other row is covered. In exchange, a click on about the first six
  characters of the URL lands on a button.
- Pointing at a ` ``` ` block or a `:::` block shows one Copy button over the first characters of
  its opening fence (` ``` ` or `:::`). Pointing at a fence line shows it too. Pressing it sends the
  lines between the fences to Swift with `copy`. It has the same form as a link's buttons, and is
  placed the same way. It goes when the pointer leaves the block or the editor, and when the text
  changes.
  - It doesn't use `hoverTooltip`: the pointer's position is followed with `mousemove`, and the
    button is shown with `showTooltip`. CodeMirror puts all the tooltips that pointing shows
    (`hoverTooltip`) in one box, so pointing at a link inside a block would put the link's buttons
    and the Copy button in one box, and neither would be at its intended place. As a separate
    tooltip, each shows on its own row. The button is inside the editor's element too, so pointing
    at it doesn't make it go. The block is looked up again only when the pointer moves to another
    line.
  - A ` ``` ` block is found with the Markdown parser's `FencedCode` (`~~~` is treated the same).
    Code written with an indentation of four or more characters has no fence lines, so it gets no
    button. A block that isn't closed is taken to run to the end, as the parser takes it.
  - The parser doesn't read `:::` blocks, so they are found from the characters of the lines
    (`codeBlockAt`). Of the lines that start with three or more colons, a line of colons alone
    closes the innermost open block (if it has at least as many colons as that block's opening
    line). Any other such line opens a block. So a `:::` block can be put inside one that is fenced
    with `::::`, as in markdown-it and Pandoc. `:::` inside a ` ``` ` block is treated as code.
  - With nested blocks, the innermost block is the one that counts. A ` ``` ` block inside a `:::`
    block takes precedence.
  - The lines copied lose as much leading whitespace as the opening fence's indentation, so that
    code in a list item can be pasted as it is. In a block inside a quote, the `> ` at the start of
    the lines stays.
  - While the pointer moves within the block, the same button stays in use, and its ✓ after a press
    isn't cleared.
- With the cursor in or next to math, that math is typeset by KaTeX and shown in a box laid over the
  note under the math (`math.js`). This box is called the popup below. The note still shows what was
  written, and no marks are hidden: this isn't the live rendering that §1 puts out of scope. It is
  for checking the typeset result while writing math.
  - `mathAt` decides what is math. There are three kinds: `$…$` and `\(…\)` within a line; `$$…$$`
    and `\[…\]`, which may run over several lines; and a LaTeX environment with nothing around it.
    The environments are limited to those that KaTeX reads outside math: `equation`, `align`,
    `alignat` and `gather`, each with or without `*`. So math pasted straight from a LaTeX
    manuscript shows too. Equations in a manuscript often have a `\label`, which KaTeX doesn't know.
    So KaTeX is given a macro that reads the argument, drops it and shows nothing.
  - `$…$` is told apart from the `$` of prices and the like by Pandoc's rule: it is math only with
    no space right after the first `$` or right before the last, and no digit right after the last.
    `$5 and $10` isn't math. Neither is `\$`, nor a `$` in code (in a ` ``` ` block, in an indented
    block, or between `` ` ``). Something that starts or ends in code isn't math either: with a
    `` `$HOME` `` after the price `$10`, what is between them isn't math.
  - `\(…\)` and `\[…\]` are math only when closed, because in Markdown `\(` and `\[` are also the
    escapes that write a plain bracket. Even so, a closed pair such as `\[1\]` is math, and the
    popup shows with the cursor in it. The note's text doesn't change, so this is accepted. Pandoc
    too has this notation as an extension that is off by default (`tex_math_single_backslash`), and
    names as its drawback that `(` and `[` can no longer be escaped. The `\\]` inside `\[…\]` (the
    `\\` of a line break followed by `]`) doesn't close it.
  - Math ends at a blank line. A `$$` or an environment that isn't closed is math up to the blank
    line. So forgetting to close `$$` doesn't turn the rest of the note into math. `mathAt` also
    needs to read only the paragraph with the cursor (the lines between blank lines). With nothing
    between the `$$`, there is no math.
  - The popup shows under the last row of the math. Where it doesn't fit below, it shows over the
    first row (CodeMirror chooses which). It is at most as wide as the panel and half as tall, and
    what doesn't fit scrolls inside the popup.
  - The cursor's popup is hidden while the note doesn't have the focus, when the cursor doesn't show
    either. This also keeps the popup from covering the rows under a match while the switcher goes
    through a search's matches. A click on the popup doesn't take the focus from the note. If it
    did, the popup would hide, and typing would no longer reach the note.
  - Pointing at math also shows the same popup at once. Pointing at math whose cursor popup is
    showing doesn't show a second one.
    - Math within a line (`$…$` and `\(…\)`) is shown with `hoverTooltip` and a delay of 1 ms, like
      a link's buttons.
    - A display (`$$…$$`, `\[…\]` or an environment) shows on pointing anywhere on its lines, like a
      code block's Copy button. The empty space at the right of a line counts too. The pointer's
      line is followed with `mousemove`, and the popup is shown with `showTooltip`. The popup is
      inside the editor's element too, so moving the pointer onto it doesn't make it go. The display
      is looked up again only when the pointer moves to another line.
  - Math in a link's text (`[what $x$ is](https://…)`) doesn't show on pointing, only with the
    cursor in it. CodeMirror puts every `hoverTooltip` in one box, so showing it would put the
    link's buttons and the math in one box, and the buttons would no longer be at their usual place.
  - KaTeX is loaded from `web/katex/` when math is first shown. It isn't included in `editor.js`.
    The page is loaded at launch by two WKWebViews, the panel's and the switcher's. If KaTeX were
    included, its 273 KB script would be parsed twice at every launch, even for people who don't use
    math.
  - For math that KaTeX can't read, KaTeX's error message shows in place of the math.
  - An equation number follows the math at its right. KaTeX puts equation numbers at the right edge
    of the display area, but the popup is only as wide as the math, so left alone the number would
    lie over the math. Numbers start from (1) in each popup.
  - KaTeX doesn't have the commands of LaTeX's physics package. So macros that give the same results
    are defined in `physics.js` and given to KaTeX. Those defined include `\expval`, `\mel`,
    `\dyad`, `\comm`, `\qty( )`, `\abs`, `\norm`, `\dv`, `\pdv`, `\Tr` and `\vb`. With `*`, brackets
    aren't sized to what is in them, as in physics. `\braket{a|b}`, the notation of the braket
    package, is left as KaTeX reads it. `\div` stays ÷, and the divergence is written `\divergence`.
    Matrices (`\mqty`), the long names (such as `\commutator`) and the automatic sizing of the
    brackets of `\sin(…)` aren't defined.
  - `katex-physics` from npm isn't used. When it turns arguments back into a string, it joins
    `\alpha x` into `\alphax`, because KaTeX drops the space after a command.
- The character count (the number of graphemes, without line breaks) shows at the bottom right, as
  "1,234 characters".
- The footer lies over the note, and the note runs to the bottom of the panel. The note is hidden
  only behind the footer's texts (the character count and the message), and fades out over the 12 px
  before them. Where the footer is empty, the note shows through as it is. The note has room at its
  end, so its last line can scroll up clear of the footer. The line with the cursor is also kept
  clear of the footer.
- An `EditorState` is kept for each note, so that the undo history and the cursor's position survive
  switching notes while the app runs. A note whose text was changed from outside is opened again
  with a new state.
- With Show whitespace turned on in Settings, `highlightWhitespace()` shows a space as a dot (small,
  in the middle of each space, as in VS Code) and a tab as an arrow, and a full-width space (U+3000)
  gets a box around it. All three are drawn in the same faint color: VS Code's whitespace color with
  its opacity raised by 10 points.
- The Tab key inserts no tab character: it adds spaces at the start of the line (`indentWithTab`).
  How many (`indentUnit`) is chosen in Settings, 2 or 4. ⇧Tab takes as many away.
- Showing whitespace and the number of spaces that Tab adds are part of each note's state. So the
  current settings are applied again each time a note opens.

The following were confirmed in the source.

- `@codemirror/view` has no code that ignores key repeats (`event.repeat`). So holding ⌘Z is
  expected to repeat undo.
- With nothing selected, ⌘C and ⌘X copy and cut the whole line (as in VS Code).

### 5.6 How keys are routed

A non-activating panel takes the keys even while the app is inactive. This is the case between
showing the panel and the app becoming active, and when macOS turns the activation down (§5.1). The
main menu's key equivalents can't be relied on then. So the panel handles keys itself, whether the
app is active or not. tinycast also handles keys in its panel for this case
(`NotesPanel.performKeyEquivalent`). While the app is active too, AppKit calls the key window's
`performKeyEquivalent` before the main menu, so the route doesn't change. In this design, a key is
handled in the following order.

1. `NotePanel.performKeyEquivalent` handles the app's commands (⌘N, ⌘P, ⌘F, ⌘Y, ⌘W, ⌘O, ⌘1 to ⌘9,
   ⌘,, ⇧⌘/, ⌘Q). Key repeats are ignored. The panel shortcuts that can be changed in Settings (⌃Tab,
   ⌃⇧Tab, ⌃⌘M) are taken before this, by a local monitor (§5.8). The switcher's window is a
   `NotePanel` too, with the same commands and shortcuts.
2. The same place takes ⌘X, ⌘C and ⌘V, and sends `cut:`, `copy:` and `paste:` to the first responder
   with `NSApp.sendAction`. In the WKWebView, WebKit fires the DOM's clipboard events, which
   CodeMirror handles. While the note's name is being edited, the text field handles them.
3. Only while the note's name is being edited (the first responder is an `NSText`), ⌘A, ⌘Z and ⇧⌘Z
   are handled in the text field (select all, undo, redo). In the editor, these keys reach
   CodeMirror in the next stage.
4. Everything else is passed to `super`. The WKWebView turns it into a DOM `keydown`, which
   CodeMirror's keymaps handle (⌘Z, ⇧⌘Z, ⌘A, ⌘D, ⌘⌫, ⌘← and so on). Key repeats aren't stopped on
   this route.
5. Esc is handled by CodeMirror first (multiple cursors go back to one). If there is nothing for it
   to do, the keymap with the lowest precedence sends `escape`. The native side closes the switcher
   if it is open, and otherwise hides the panel. When the focus is in the switcher, the switcher's
   page takes Esc and closes the switcher.

Undo and redo aren't in the menu, and in the editor the first stage doesn't handle them either.
Through the menu, WebKit's own `undo:` would be called, which could disagree with CodeMirror's
history. ⌘Z and ⇧⌘Z in the note's name use an undo history for the name alone (the `UndoManager`
that `NameField` returns from `undoManager(for:)`). WebKit may have recorded typing in the note in
the panel's shared history, and ⌘Z in the name mustn't undo the note's text. This history is emptied
when editing the name ends (as for text fields in macOS).

### 5.7 Saving

- The note is saved automatically 300 ms after typing stops. Hiding the panel, switching notes and
  quitting save without waiting.
- Files are written with `Data.write(options: .atomic)`.
- History: before a save overwrites a file, the file's contents at that moment are kept as a version
  in `History/<note name>/` in the data folder. This happens at most once every 10 minutes per note,
  and empty files aren't kept. Versions are thinned as time passes. "Open History Folder" in the
  menu bar icon's menu opens the folder. If a version can't be kept, the save still goes on.
  `docs/history.md` has the details.
- Detecting outside changes: the modification date, the size and the text from the last read or
  write are remembered. If the modification date or the size has changed, the file is read and its
  text compared. If the text is the same, it doesn't count as a change
  (`NoteStore.changedElsewhere`). This keeps `touch`, or a sync that writes the same contents again,
  from producing a conflict copy with the same contents.
  - If the file has changed when the panel is shown and there are no unsaved changes, it is read
    again.
  - If the file has changed when a save is about to happen, the original file isn't overwritten. The
    text is saved separately as `<name> (conflict 2026-11-07 1530).md`, and that note is the open
    one from then on. The footer says so.
  - If the original file is gone, it is created again under the same name.
- If a save fails, the text stays unsaved, the icon left of the note's name turns into a red
  warning, and the footer gives the reason in red. The save is tried again at the next keystroke or
  the next occasion to save.
  - While it can't be saved, the note stays open. Opening another note, creating one and moving the
    open note to the Trash are all refused, and the footer says why (`NoteStore.saveToLeave`). Going
    on would lose the text that couldn't be saved.
  - Switching the data folder isn't refused, because choosing another folder is a natural thing to
    do when the old one can't be written to. The note that couldn't be saved stays open and is saved
    in the new folder. If the new folder has a note of the same name, that note isn't overwritten:
    the text is saved to a conflict copy, as for a conflict.
  - When the page is loaded again, the file isn't read again: Swift sends the text it holds once
    more. Text that hasn't been saved comes back to the page too.
- Quitting saves first. If changes that can't be saved remain, it asks, with "Don’t Quit" (the
  default) and "Quit Anyway".
- Line breaks are saved as LF (CodeMirror turns CRLF into LF).

### 5.8 Settings

Settings are saved in `UserDefaults` and edited in a settings window of their own (SwiftUI). ⌘, or
"Settings…" in the menu bar icon's menu opens it. A control at the top (a segmented control) divides
the settings window into "General" and "Shortcuts". A click anywhere on the control switches to the
tab that isn't selected. The window is as tall as the taller tab, and keeps its height when the tab
changes.

| Item | Key | Default |
|---|---|---|
| Hot key to show or hide the panel | `hotkey.toggle` | ⌃⌘N |
| Hot key for a new note | `hotkey.create` | None |
| Hot key to search notes | `hotkey.search` | None |
| Data folder (with `Notes`, `History` and `settings.json` in it) | `dataFolder` | `~/Library/Application Support/notepanel` |
| How long the history keeps its weekly versions ("Forever" or "For 1 year". Kept in `settings.json` in the data folder, not in `UserDefaults`. `docs/history.md` §5.6) | `keepHistory` | `forever` |
| The default place and size that ⌃⌘M moves the panel to (for each display. Set by placing the panel and pressing "Use Current". A dictionary from a display's UUID to an `NSStringFromRect` string whose origin is the display's bottom-left corner) | `defaultFrames` | Empty (on every display, the size the panel first opens with, centered) |
| The note's default text size that ⌃⌘M sets (for each display. Set with "Use Current" together with the place and size, and cleared together with them by "Reset". A dictionary from a display's UUID to pt. It is a separate key, so that the format of the values of `defaultFrames` doesn't change. Defaults saved earlier, which have no text size, are read as they are) | `defaultFontSizes` | Empty (14 on every display) |
| The note's font (chosen from a menu of the monospaced fonts on this Mac) | `fontFamily` | Empty (SF Mono) |
| The note's text size (changed with ⌘+ / ⌘− / ⌘0. Not in the settings window) | `fontSize` | 14 (9 to 36) |
| Interface text size (everything but the note: the title bar, the switcher, the footer, the settings window) | `uiFontSize` | 15 pt (chosen from a menu, from 12 to 20 pt) |
| Background opacity (the text doesn't change. Set with a slider) | `backgroundOpacity` | 0.5 (0 to 1, in steps of 0.05. 0.5 is tinycast's background) |
| Show whitespace | `showWhitespace` | Off |
| The number of spaces the Tab key adds | `indentSize` | 4 (2 or 4) |
| Next note (a panel shortcut) | `shortcut.nextNote` | ⌃Tab |
| Previous note (a panel shortcut) | `shortcut.previousNote` | ⌃⇧Tab |
| Move to the default place and size (a panel shortcut) | `shortcut.defaultFrame` | ⌃⌘M |
| Show the menu bar icon | `showMenuBarIcon` | On |
| Open at login | (the state of `SMAppService`) | Off |

- A hot key is recorded by clicking its button and then pressing the keys. Esc cancels, and the ×
  button removes the hot key. While recording, the hot keys are taken off for the time being, and
  they aren't registered again even if settings change, as by another field's × button. They are
  registered again when recording ends.
- Only one field records at a time. Clicking another field's button while recording moves the
  recording to that field. If two fields could record at once, the one that finished first would
  register the hot keys again, and their keys would no longer reach the field still recording
  (pressing them would only show or hide the panel).
- Recording goes on only while the settings window is the key window and shows the Shortcuts tab. It
  ends on switching to the General tab, on moving to another window or app, and on closing the
  settings window (`SettingsModel.stopRecording`). Left going, the recording field would take the
  keys typed in the note panel, and the hot keys would stay off.
- Recording doesn't accept a combination that would take away typing or other keys
  (`allowsShortcut`, `ShortcutRecorder.record`). When it doesn't accept one, it beeps, goes on
  recording, and shows the reason in red under the field's name. The check is made only when
  recording; values that are already saved are used as they are.
  - A panel shortcut must include ⌘ or ⌃. The local monitor gets keys before the editor does, so a
    combination with only ⇧ or ⌥ would take away typing (⇧A, and ⌥A for å) or the editor's keys
    (⇧Tab to outdent, ⌥↑ to move a line).
  - A hot key, which works from any app, must include ⌃ or ⌥, or be a combination with ⇧⌘. A
    combination with ⌘ alone (such as ⌘C) is what every app uses for its own commands. A combination
    with ⌥ alone (such as ⌥Space) is accepted, because launchers often use one.
  - The same keys as any of the other five shortcuts aren't accepted, nor are the keys that the
    panel always handles in `performKeyEquivalent` (the text size keys such as ⌘+; the app's
    commands such as ⌘N, ⌘W and ⌘1 to ⌘9; and ⌘X, ⌘C and ⌘V; `NotePanel.takes`). The editor's keys
    aren't checked. CodeMirror's keymaps are on the JS side and there are many of them, including
    Emacs-style keys such as ⌃A, so a copy of them in Swift would drift out of step.
- Even if another app has registered the same keys as a hot key, notepanel's registration succeeds,
  and pressing the keys reaches both apps. notepanel can't detect this overlap. While recording,
  notepanel's hot keys are off, so those keys reach only the other app, and not the field. The same
  happens when the feature is turned off in the other app but its hot key is still registered.
- For this reason, the fields that have a default (Show or hide notes, Next note, Previous note,
  Default place) can go back to their default without recording. While a field's keys differ from
  its default (also when the shortcut has been removed), a ↺ button
  (`arrow.counterclockwise.circle.fill`) shows left of the × button, and pressing it puts the
  default back (`ShortcutRecorder.reset`). If another field uses the default's keys, the default
  isn't put back: as when recording, there is a beep, and the reason shows in red under the field's
  name. The keys of the panel's commands aren't compared, because those commands are combinations
  with ⌘ alone or with ⇧⌘, and every default includes ⌃. The reason goes away when recording starts
  or ends, or when the shortcut changes.
  - Each field has its own button; there isn't one button that puts them all back. Usually only one
    shortcut needs putting back, and putting all of them back would also undo the others that were
    changed on purpose. New note and Search notes have no default (putting it back would be the same
    as removing the shortcut), so they have no button.
- The interface text size is chosen from a menu. The settings window itself takes this size, and
  changes size with each choice, so with up and down arrows (a stepper) the arrows would move at
  each press. With a slider, the knob would move during the drag too. A menu needs only one choice.
- The background opacity is changed with a slider. The settings window keeps its size, so the knob
  stays under the pointer during a drag, and the panel changes along with the drag. The background
  is made of glass (a blur before macOS 26) and a scrim over it (black at 40% in dark mode, white at
  55% in light mode). At 0.5 it is this original background. Below 0.5 the glass and the scrim fade
  by the same proportion, and at 0 there is no background. Above 0.5 the scrim gets denser, and at 1
  it is opaque (black or white). The text's color doesn't change.
- The slider moves in steps of 5%, and on macOS 26 it shows 21 tick marks of the same form, one for
  each step. Left alone, that doesn't show where the default in the middle is. So a short mark (2 ×
  4 pt, in the secondary color) right under the middle of the slider makes only the middle tick look
  a little longer. The mark is outside the slider's frame, so it doesn't depend on where and how the
  system draws the ticks. On macOS 14 and 15, which show no ticks, the mark still shows the middle.
- Even with no background, clicks reach the panel, not the app behind it (`ignoresMouseEvents` is
  set to `false` explicitly). At 0 the shadow is turned off. The shadow follows the shape of what is
  drawn in the panel, so with no background it would outline the letters.
- The settings window is 26 times the interface text size wide (390 pt at 15 pt).
- The settings window's title, "Settings", is in the middle of the title bar. From macOS 26 a
  window's title sits at the left end, so the system's title is hidden (`titleVisibility = .hidden`)
  and the same text is shown in the middle, in the title bar's font (`centerTitle`). While the
  window isn't the key window, the text is dimmed as the system's title is.
- Panel shortcuts are taken by a local monitor of `NSEvent`, before AppKit routes the key. In
  `sendEvent`, ⌃Tab had already been used to move the focus (to the title field). When another note
  is opened while a name is being typed in the title field, the typing is committed first, and the
  typed name goes to the note it was typed for. Cycling repeats while the key is held, and ⌃⌘M
  doesn't. A shortcut that doesn't repeat still takes the key repeats, so that they don't reach the
  editor. Cycling goes in the switcher's order (pinned notes first, then most recently modified
  first), and wraps around from one end to the other.
- Cycling skips a note that can't be opened, such as one that isn't UTF-8. Otherwise cycling would
  stop just before that note.
- The default place and size aren't entered as numbers. With several displays, coordinates are hard
  to make sense of, so the panel is put where it should go and then "Use Current" is pressed. The
  text size is set along with them by "Use Current", after changing it in the panel with ⌘+ / ⌘−.
  "Reset" goes back to the standard. Both change the default of the display the panel is on (the one
  most of it overlaps).
- The "Default place" section shows only the display the panel is on. With a row for every display,
  rows for displays connected only once, such as a projector, would stay for good. The heading is
  "Default place ⌃⌘M" (⌃⌘M being the shortcut as it is set, in a faint color, and absent if the
  shortcut has been removed), with "Reset" and "Use Current" at its right, all on one line ("Use
  Standard" didn't fit in the width of 390 pt). Inside the box, the display's name is at the left,
  and under it, in small text, "Standard · width × height, centered · text size pt" or "Custom ·
  width × height at (x, y) · text size pt". The space before pt is a no-break space, so that "16 pt"
  isn't split when the line wraps. The name wraps to at most two lines. The position is the top-left
  corner of the frame that ⌃⌘M gives the panel (`placeOnDisplay`), with the display's top-left
  corner as the origin and y counted downward (the usual direction for screen coordinates; AppKit's
  origin is the bottom-left corner with y upward, so the value is converted when it is shown). The
  digits are monospaced, so that the text doesn't shift when the values change. At the right is a
  small picture of the display, in which a square in the accent color shows where ⌃⌘M puts the panel
  and how large. The picture has the display's aspect ratio, at a size that fits in 64 × 36 pt (in
  proportion to the interface text size), with the menu bar drawn as a band, a base for a built-in
  display and a stand for an external one. Pressing "Use Current" or "Reset" moves the square to the
  new place. The picture says the same as the text beside it, so VoiceOver doesn't read it. When the
  panel moves to another display (`windowDidChangeScreen`), the section changes to show that
  display.
- The 0 in a key's label (such as ⌘0) is slashed, so that it is easy to tell from the letter O. SF
  Pro's 0 has no slash, so the 0 alone is in the font's monospaced variant, SF Mono (`keysText`).
  This is used in the settings window's headings and in the list of keys.
- Changes take effect at once (on `UserDefaults.didChangeNotification`, only the settings that have
  changed are applied).

### 5.9 Bridge messages

The note's page and the switcher's page each have an `EditorBridge` of their own. The two pages
don't talk to each other directly; Swift passes their messages on. On ⌘F, Swift calls `findText()`
in the note's page and gets the selected text.

Table 3: Messages between Swift and JS

| Direction | Name | Contents |
|---|---|---|
| Swift→JS | `open` | `{id, text, opening, land}`: opens a note. If the JS side has a state with the same text, it is reused. `opening` is a number that Swift raises by 1 each time it sends a note. `land` is the match to put the cursor on, when the note is opened from a row of the switcher (`docs/switcher.md` §5) |
| Swift→JS | `renamed` | `{from, to}`: tells both pages of a rename, or of a save to a conflict copy. JS renames the note's state, and the note in the switcher's list |
| Swift→JS | `trashed` | A note's name: the state kept for it is dropped |
| Swift→JS | `side` | Makes the page the switcher's page |
| Swift→JS | `switcher` | `{notes, current, key, find, force, toggle, dismiss, picked}`: sent to the switcher's page, to open or close the switcher. With `find` true the focus goes to the search field, and with it false to the list; if the switcher's window has the focus (`key`) and the focus is already there, the switcher closes. With `toggle` true it closes wherever the focus is. With `force` true it doesn't close. With `dismiss` true, Esc in the switcher hides the panel too. `picked` is text to search for at once (`docs/switcher.md` §5) |
| Swift→JS | `close` | Closes the switcher |
| Swift→JS | `notes` | Updates the switcher's list |
| Swift→JS | `marks` | The text in the switcher's search field: the note's page makes the marks on the matches in the open note again. When the switcher closes, an empty string clears the marks |
| Swift→JS | `current` | The name of a note opened from outside the switcher's list (by ⌃Tab and the like). The switcher's page selects its row |
| Swift→JS | `focus` | Takes the focus. The note's page gives it to the editor (or to the history view if that is open), and the switcher's page to the list or the search field, whichever had it |
| Swift→JS | `options` | `{fontFamily, fontSize, uiFontSize, showWhitespace, indentSize}` |
| Swift→JS | `status` | A message to show in the footer (an empty string clears it). If it isn't empty, the history view closes |
| JS→Swift | `ready` | The page has loaded. Messages sent before this wait on the Swift side |
| Swift→JS | `history` | `{id, versions: [{date, text}]}`: opens or closes the history view. `date` is ISO 8601 |
| JS→Swift | `changed` | `{opening, text}`: sent on every edit. `opening` is the number received with `open`, and Swift doesn't take text whose number differs from the current one. So text typed right before a key handled by Swift switched notes, arriving late, doesn't become another note's text. Swift decides when to save |
| JS→Swift | `select` | `{id, land}`: opens the note of a row of the switcher. Swift puts `land` into `open` |
| JS→Swift | `trash` | `{id}`: an action in the switcher |
| JS→Swift | `marks` | `{query}`: the text in the switcher's search field. Swift passes it to the note's page |
| JS→Swift | `switcherShown` | `{shown, height}`: whether the switcher has opened or taken the focus, or closed. While it is open, Swift shows the switcher's window at the panel's left (§5.4). `height` is the limit on that window's height (ten note rows) |
| JS→Swift | `sideWidth` | `{width}`: the width worked out from the drag on the switcher's left edge |
| JS→Swift | `orderPins` | `{ids}`: the order of the pinned notes after reordering |
| JS→Swift | `pin` | `{id}`: pins or unpins a note |
| JS→Swift | `openURL` | `{url}` |
| JS→Swift | `copy` | `{text}`: writes to the clipboard (Copy among a link's buttons, the Copy button of a code block, and copying an earlier version) |
| JS→Swift | `escape` | Esc, when nothing else handled it. From the note's page, it closes the switcher if it is open, and otherwise hides the panel. From the switcher's page, it hides the panel |
| JS→Swift | `historyShown` | `{shown}`: whether the history view has opened or closed. Used for how the save icon looks (§5.2) |

## 6. Keys

Table 4: The app's commands (handled in `NotePanel`)

| Key | What it does | Origin |
|---|---|---|
| ⌘N | New note | tinycast |
| ⌘P | Opens the switcher with the focus in the list. Closes it if the focus is already in the list | tinycast |
| ⌘F | Opens the switcher with the focus in the search field. Closes it if the focus is already in the search field. With text selected within one line of the note, searches for that text (`docs/switcher.md` §4.1) | VS Code |
| ⌘Y | Opens the history view of the open note. Closes it if it is open (`docs/history.md` §5.5) | Browser history |
| ⌘W | Hides the panel | tinycast |
| ⌘O | Opens the notes folder in Finder with the open note's file selected | tinycast |
| ⌘, | Opens the settings window. Closes it if it is open (it also works in the settings window and the list of keys) | New |
| ⇧⌘/ | Opens the list of keys. Closes it if it is open (it also works in the settings window and the list of keys. The list also opens from the Shortcuts tab of the settings window and from the menu bar icon's menu) | The Help key of macOS |
| ⌘+ / ⌘− / ⌘0 | Make the note's text larger / smaller / the default size (the default of the display the panel is on; §5.2). They repeat while held | VS Code |
| ⌃⌘M | Moves the panel to the default place and size of the display with the mouse pointer, and sets the note's text size to that display's default. Pressed again right away, it puts things back (§5.2. It can be changed in Settings) | New |
| ⌃Tab / ⌃⇧Tab | Open the next / previous note (they can be changed in Settings) | New |
| ⌘1 to ⌘9 | Open the first to ninth pinned note | Browser tabs |
| ⌘Q | Quits (it saves first, and asks if there are changes that can't be saved. It also works in the settings window and the list of keys) | Standard |
| Esc | Closes, in this order: multiple cursors → the switcher or the history view → the window. A panel that the search hot key brought up closes together with the switcher (§5.4) | tinycast + CodeMirror |

Table 5: Editing (CodeMirror 6's standard keymap, which is almost the same as Heynote's bindings on
macOS)

| Key | What it does | CodeMirror command |
|---|---|---|
| ⌘Z / ⇧⌘Z | Undo / redo (they repeat while held) | `undo` / `redo` |
| ⌘⌫ | Deletes to where ⌘← goes. At the start of a line, deletes the line break before it | Custom (`deleteHome`) |
| ⌘← / ⌘→ | To the start of the text (after the markers; pressed again, to the start of the line) / to the end of the line | Custom (`home`) / `cursorLineBoundaryForward` |
| ⌥← / ⌥→, ⌥⌫ | Move by word, delete a word | `cursorGroupLeft` / `Right`, `deleteGroupBackward` |
| ⌥↑ / ⌥↓ | Move the line | `moveLineUp` / `Down` |
| ⇧⌥↑ / ⇧⌥↓ | Copy the line | `copyLineUp` / `Down` |
| ⇧⌘K | Delete the line | `deleteLine` |
| ⌘Enter / ⇧⌘Enter | Insert a line below / above | `insertBlankLine` / custom (`insertLineAbove`) |
| ⌘L | Select the line (pressed again, the selection extends to the next line) | `selectLine` |
| ⌘D / ⇧⌘L | Add the next match to the selection / select all the matches | `selectNextOccurrence` / `selectSelectionMatches` |
| ⌘⌥↑ / ⌘⌥↓ | Add a cursor above / below | `addCursorAbove` / `Below` |
| ⌥-click, ⇧⌥-drag | Add a cursor, select a rectangle | Set to match VS Code (§5.5) |
| ⌘-click | Open a link | Custom |
| Click on `[ ]` / `[x]` | Tick / clear a task | Custom (`toggleTask`) |
| Tab / ⇧Tab, ⌘] / ⌘[ | Indent / outdent | `indentMore` / `indentLess` |
| Enter | Continues a bulleted list, a numbered list or a list of tasks. Ends the list at an empty item | `insertNewlineContinueMarkup` |
| ⌘B / ⌘I / ⇧⌘X / ⌘E | Wrap the selection in `**`, `*`, `~~` or `` ` `` (bold / italic / strikethrough / code), or take the marks away if it is already wrapped. Spaces and line breaks at the ends of the selection are left outside the marks. With only a cursor, an empty pair is inserted with the cursor inside it | Custom (`toggleMark`) |
| ⌘K | Makes the selection `[selection]()`, with the cursor in `()`. If the selection is a URL, makes it `[](URL)`, with the cursor in `[]` | Custom (`insertLink`) |

## 7. Technical risks

Table 6: What to check on a Mac (R1 to R6 are for M0, R7 to R12 for the activation of §5.1, R13 for
the panel's subrole in §5.2, and R14 for the math of §5.5)

| ID | Risk | How to check | If it fails |
|---|---|---|---|
| R1 | Whether keys reach the WKWebView and the caret blinks, when a non-activating panel becomes key with the app still inactive | Call the panel up with the hot key while using another app, and type | Call `NSApp.activate()` when showing the panel instead |
| R2 | Japanese IME: Enter during composition doesn't break the line, and the committed text isn't misplaced | Type hiragana, and convert, commit and press Enter over and over | The same as for R1 |
| R3 | Whether the mouse cursor turns into an I-beam. It is a known problem that it doesn't in a non-activating panel | Move the mouse over the editor | Accept it, since the harm is small, or do the same as for R1 |
| R4 | Whether `keydown` arrives repeatedly while ⌘Z is held | Hold ⌘Z for 2 seconds | Take the repeats in `NotePanel` and call JS's `undo` directly |
| R5 | Whether the panel shows over full-screen apps | Call it up with Safari, QuickTime and Keynote in full screen | Raise `level` (try `.statusBar`, then `.screenSaver`) |
| R6 | Whether the cursor is in place when the panel shows | Type right after it shows | Call `view.focus()` in JS after `makeFirstResponder(webView)` (implemented) |
| R7 | Whether the app becomes active when the panel takes the keys. macOS may turn the activation down | While using another app, give the panel the focus with the hot key, with "Show Notes" in the menu bar icon's menu, and with a click on the panel, and see each time whether a shortcut of Rectangle or the like moves the panel | When it is turned down, things work as with the app inactive, and the window of the app underneath moves. Look for another way to activate the app |
| R8 | Whether the focus goes back to the app that was in use when the panel hides, so that typing goes on there | Over Safari, show the panel, hide it, and type in Safari. Then, over Safari, show the panel, click another app, click the panel, and hide it with ⌘W. It is right if the focus goes back to that other app | If the focus doesn't go back, review how it is returned (`NSRunningApplication.activate`). If it goes back to the wrong app, review when the frontmost app is noted |
| R9 | Whether, when the app is made active over a full-screen app, the panel stays up over it and the Space doesn't change | Call the panel up with Safari in full screen. Try it also with the settings window left open in another Space. Also switch Spaces with the focus in the panel and then hide it, and see that it doesn't go back to the first Space | Make whether to activate the app a setting |
| R10 | Whether, with Stage Manager in use, showing the panel leaves the windows of the app underneath where they are | Turn Stage Manager on and show the panel over another app | The same as for R9 |
| R11 | Whether a window manager moves the panel while the switcher has the focus (whether the override of `accessibilityFocusedWindow` is used) | Open the switcher with ⌘P or ⌘F, and press a shortcut of Rectangle or the like | Override the older `accessibilityAttributeValue(_:)` to return the same window |
| R12 | Whether the routing of keys (§5.6) and the Japanese IME work the same while the app is active | Press ⌘Z, ⌘A, ⌘C, ⌘V and ⌘W in the panel and in the switcher. Repeat the check of R2 | Find the keys that work differently, and handle them on the route of §5.6 |
| R13 | Whether a window manager also resizes the panel | Run "Left Half" and "Maximize" in Rectangle or the like. Try it also while the switcher has the focus | In Accessibility Inspector, check the panel's `AXSubrole` and whether its `AXSize` can be set |
| R14 | Whether the WKWebView can load the script, styles and fonts in `web/katex/`. The page is opened from a `file:` URL, and KaTeX is loaded later | Write `$a^2$` in a note and put the cursor in it. See whether the popup shows the math in KaTeX's fonts | If only the fonts can't be read, embed them in the styles as data URIs. If the script can't be read either, include it in `editor.js` |

## 8. Feature list (decided)

This shows each feature's class in v0.1 (required, recommended or optional) and the decision that
was made.

### A. Showing and hiding

| ID | Feature | Class | Decision |
|---|---|---|---|
| A1 | A global hot key shows and hides the panel (⌃⌘N by default) | Required | Adopted |
| A2 | A global hot key creates a new note and shows it | Recommended | Adopted |
| A3 | A global hot key opens the switcher and shows it | Recommended | Adopted |
| A4 | Menu bar icon | Required | Adopted |
| A5 | Hiding returns the focus to the app that was in use | Required | Adopted |
| A6 | Shows on every desktop, and over other apps in full screen | Required | Adopted |
| A7 | Open at login | Optional | Adopted |

### B. Window

| ID | Feature | Class | Decision |
|---|---|---|---|
| B1 | A non-activating floating panel | Required | Adopted |
| B2 | The height stretches and shrinks to fit the contents | Recommended | Dropped in v0.4 (J1) |
| B3 | The width and position are remembered | Required | Adopted |
| B4 | The note's name shows in the title bar | Required | Adopted |
| B5 | Buttons in the title bar (new, list, open folder) | Optional | Adopted |
| B6 | A double-click on the title bar moves the panel to the top right | Optional | Not adopted |
| B7 | Follows light and dark | Recommended | Adopted |
| B8 | ⌘W and Esc hide the panel, and ⌘Q is disabled | Required | Adopted (disabling ⌘Q was dropped later, and ⌘Q quits) |
| B9 | ⌃⌘M (at first ⌥⌘0) moves the panel to its default place and size, and pressed again, back. The default can be set for each display in Settings (§5.2, §5.8) | Optional | Adopted (added after v0.4. The default for each display and changing the key were added later) |

### C. Managing notes

| ID | Feature | Class | Decision |
|---|---|---|---|
| C1 | One .md per note, only directly inside the notes folder | Required | Adopted |
| C2 | Choosing the notes folder (in the settings window. K2 changed this to choosing the data folder) | Required | Adopted |
| C3 | Opens the note that was open last | Required | Adopted |
| C4 | New notes (`Untitled.md`, `Untitled 2.md` and so on) | Required | Adopted |
| C5 | While a note is `Untitled`, its first line is its display name | Recommended | Adopted |
| C6 | Renaming (a click on the note's name in the title bar) | Optional | Adopted (v0.4 dropped renaming in the switcher) |
| C7 | Moving to the Trash (⌘⌫ in the switcher) | Recommended | Adopted |
| C8 | ⌘O opens the notes folder in Finder | Optional | Adopted |
| C9 | The first launch opens a welcome note | Optional | Adopted |

### D. Switcher

| ID | Feature | Class | Decision |
|---|---|---|---|
| D1 | ⌘P lists the notes by when they were modified, and ↑↓ and Enter open one | Required | Adopted |
| D2 | Searching titles and text | Recommended | Adopted |
| D3 | Fuzzy search (for titles. Text is matched by substring) | Optional | Adopted |

### E. Editing

| ID | Feature | Class | Decision |
|---|---|---|---|
| E1 | The standard keymap (Table 5) | Required | Adopted |
| E2 | ⌘Z and ⇧⌘Z repeat while held | Required | Adopted |
| E3 | Multiple cursors (⌘D, ⇧⌘L, ⌘⌥↑↓, ⌥-click) | Required | Adopted |
| E4 | Rectangular selection (⇧⌥-drag) | Recommended | Adopted |
| E5 | Search and replace panel (⌘F, ⌘G) | Required | No longer adopted (L4. Searching is done in the switcher, and there is no replace) |
| E6 | Tab and ⇧Tab indent | Recommended | Adopted |
| E7 | Line wrapping | Required | Adopted |
| E8 | Each note keeps its undo history and cursor position (while the app runs) | Recommended | Adopted |
| E9 | Settings for the font and its size | Recommended | Adopted |
| E10 | A placeholder in an empty note | Optional | Not adopted |
| E11 | Markdown highlighting | Optional | Adopted |
| E12 | Enter continues a list, and ends it at an empty item | Optional | Adopted |
| E13 | Pasting a URL over selected text makes `[text](url)` | Optional | Adopted |
| E14 | Closing brackets and quotes automatically | Optional | Not adopted |
| E15 | ⌘L selects the line, and ⇧⌘Enter inserts a line above | Optional | Adopted |
| E16 | ⌘-click opens a link | Optional | Adopted |
| E17 | Character count | Optional | Adopted |
| E18 | Pointing at a link shows Open and Copy buttons (§5.5) | Optional | Adopted |
| E19 | ⌘B, ⌘I, ⇧⌘X and ⌘E add and remove formatting marks, and ⌘K makes a link (Table 5) | Optional | Adopted (moved from H after v0.4) |
| E20 | A click on a task's `[ ]` or `[x]` toggles it (§5.5) | Optional | Adopted (moved from H after v0.4. The box isn't drawn as a checkbox) |

### F. Saving

| ID | Feature | Class | Decision |
|---|---|---|---|
| F1 | Autosave after 300 ms, and saving at once on hiding, switching notes and quitting | Required | Adopted |
| F2 | Atomic writes | Required | Adopted |
| F3 | Detecting outside changes, and on a conflict saving under another name instead of overwriting | Required | Adopted |
| F4 | A save icon left of the note's name (unsaved, saved, failed) | Optional | Adopted |
| F5 | While a note can't be saved, it stays open (opening another note, creating one and moving it to the Trash are refused) | Required | Adopted |

### G. Settings

| ID | Feature | Class | Decision |
|---|---|---|---|
| G1 | Opening settings.json in an editor to edit it | Recommended | Dropped (replaced by G2) |
| G2 | A settings window, and recording shortcuts | Optional | Adopted |
| G3 | Background opacity (§5.8) | Optional | Adopted |

### I. Features added or changed in v0.3

| ID | Feature | Contents |
|---|---|---|
| I1 | The file name follows the first line | §5.3. Replaces C5 (the first line as the display name) |
| I2 | Backups | §5.7 |
| I3 | Asking before quitting with text that can't be saved | §5.7 |
| I4 | Toolbar | §5.2. The title is in the middle, and renaming in the title bar (part of C6) is dropped |
| I5 | ⌘+ / ⌘− / ⌘0 | The note's text size |
| I6 | A setting for the interface size | §5.8. 150% by default |
| I7 | Row buttons in the switcher, and asking before moving a note to the Trash | §5.4, §5.3 |
| I8 | The setting for the maximum height is dropped | §5.2 |

### J. Features added or changed in v0.4

| ID | Feature | Contents |
|---|---|---|
| J1 | The panel keeps its size | §5.2. B2 (adjusting the height automatically) is dropped |
| J2 | Renaming in the title bar | §5.2. A click on the note's name in the middle. This takes back "no longer editable" of I4 |
| J3 | A compact toolbar | §5.2. Less space above and below |
| J4 | The interface text size as a menu in pt | §5.8. Replaces the percentage of I6. 15 pt by default |
| J5 | Fixed rows in the switcher | §5.4. No dates, and the pin and trash buttons always show. Renaming in the switcher is dropped |
| J6 | Pinning | §5.4 |
| J7 | Cycling through notes | §5.8. ⌃Tab / ⌃⇧Tab, which can be changed in Settings |

### K. Features added or changed with the history

`docs/history.md` has the design.

| ID | Feature | Contents |
|---|---|---|
| K1 | A history for each note | Replaces I2 (backups) and the deletion after 30 days. Versions are thinned as time passes |
| K2 | Data folder | Replaces choosing the notes folder of C2. It holds `Notes`, `History` and `settings.json` |
| K3 | The history view (⌘Y) | Lists the versions, and copies a whole one or part of one. The note doesn't change |
| K4 | A setting for how long the history is kept | "Forever" (the default) or "For 1 year". Kept in `settings.json` in the data folder |
| K5 | Opening the history from the save icon | §5.2. Under the pointer it turns into a clock, and while the view is open it is in the accent color |

### L. Features added or changed with the switcher

`docs/switcher.md` has the design.

| ID | Feature | Contents |
|---|---|---|
| L1 | Searching by search terms | Changes D2. Finds the notes that have every search term, the terms being split at whitespace, without regard to full-width and half-width forms |
| L2 | Listing the matching lines | Under a heading with the note's name, all the lines of the text that contain a search term are listed. The matches are underlined |
| L3 | The switcher at the panel's left | The switcher doesn't cover the note: it comes up in a window of its own, outside the panel at its left. Selecting a row in the list shows that row's note in the panel beside it |
| L4 | Searching with ⌘F | Replaces E5. Typing in the search field marks the matches in the open note, and lists its matching lines at the top of the list. The matching lines of the other notes are listed under them |
| L5 | Search history | ↑↓ in the search field go through earlier searches |
| L6 | Esc also hides the panel | Only when the search hot key or the menu has brought up a hidden panel |

### M. Features added or changed for window managers

| ID | Feature | Contents |
|---|---|---|
| M1 | The app is made active when the panel takes the keys | §5.1. The non-activating panel of B1 doesn't change. Rectangle and the like move the panel, not the window of the app underneath |
| M2 | The panel can be moved while the switcher has the focus too | §5.2. As its focused window, the app answers with the panel, not the switcher's window |
| M3 | The panel is reported as a floating window | §5.2. Rectangle and the like not only move the panel but resize it too |

### N. Features added for showing math

| ID | Feature | Contents |
|---|---|---|
| N1 | Math popup | §5.5. The math with the cursor is typeset by KaTeX and shown in a popup under the math. What the note shows doesn't change |
| N2 | Showing on pointing | Pointing at math also shows the same popup at once. A display shows on pointing anywhere on its lines |
| N3 | What is math | `$…$`, `\(…\)`, `$$…$$`, `\[…\]`, and environments such as `\begin{align}` with nothing around them. The `$` of prices and the like is left out by Pandoc's rule |
| N4 | Commands of the physics package | `\expval`, `\pdv`, `\qty( )` and others are defined as KaTeX macros |

### H. Features not adopted (for reference)

| Feature | Origin | Reason |
|---|---|---|
| Live rendering of Markdown (a display that hides the marks) | tinycast | Not a priority. It is also the cause of the problem with ⌘← |
| Formatting bar, heading menu | tinycast | Features that assume rendered Markdown (the formatting keys such as ⌘B and ⌘I were adopted as E19) |
| Snippet expansion | tinycast | A separate feature of tinycast itself |
| Blocks, calculation and currency, automatic language detection, formatting | Heynote | Not needed for notes |
| Tabs, Emacs keymap, command palette, a UI for changing key bindings | Heynote | Not asked for |
| Sync, multiple windows, images | — | Out of scope (§1) |

## 9. Non-functional requirements

- Speed of showing: the WKWebView is created at launch and kept, and showing and hiding are only the
  panel's `orderFront` and `orderOut`. The target is under 100 ms from pressing the hot key to being
  able to type (measured in M0).
- Data: with F2 and F3, there is no path that loses text.
- Japanese IME: R2 must hold.
- Permissions: neither Accessibility nor Full Disk Access is asked for.
- Accessibility: buttons have labels. The switcher has `role="listbox"`, `role="option"`,
  `aria-selected` and `aria-activedescendant`.
- Supported OS: macOS 14 or later.

## 10. Development

1. **M0, checks on a Mac**: check R1 to R6.
2. **M1, implementation**: implement every feature adopted in §8, with whatever the results of M0
   call for.

The code is written on Linux, so Swift is built and tested on macOS.

Tests:

- `NotepanelCore` (display names, naming, validating names, saving, conflicts and renaming, the
  history, where ⌃⌘M puts the panel and whether it goes back, the modifier keys of shortcuts, the
  list of pins) is checked by `NotepanelChecks`, an executable that checks with assertions
  (`swift run NotepanelChecks`). XCTest comes only with Xcode, and can't be used with the Command
  Line Tools alone.
- The editor's pure functions (fuzzy matching and ranking, finding URLs, what is math, inserting a
  line above, adding and removing formatting marks, inserting links, toggling tasks, the character
  count) are checked with Node's `node --test`. The physics macros are checked in the same tests, by
  what KaTeX typesets from them.
- CI runs `NotepanelChecks`, the universal build, `npm test` and `npm run smoke`, and checks that
  the generated files in `web/` are the same as what `npm run build` makes again.
- R1 to R6 and the IME are checked on a Mac. Use on a Mac showed no problem, so v0.4 removed the
  steps for checking from the README, and the switch for checking (`activateOnShow`). R7 to R12 were
  added with the change that makes the app active (§5.1); they were checked on a Mac and showed no
  problem. R13 and R14 haven't been checked on a Mac yet.

Build: there is no Xcode project. SwiftPM and `scripts/bundle.sh` (which makes the .app and signs it
ad hoc) are used, so that the app can be built with the Command Line Tools alone. For this reason,
SwiftUI's macros whose implementation (a macro plugin) comes only with Xcode (such as `@State` in
the macOS 27 SDK) aren't used, and state is held in `@Observable` models. `scripts/bundle.sh` builds
with `swift build --build-system native`. Swift Build, the default from Swift 6.4, records the
deployment target (14.0) as the executable's SDK version when it links with the Command Line Tools.
macOS shows an app whose SDK version is under 26 in the design from before macOS 26, so the app
would look different from the released one. CI and releases are built on GitHub's `xcode-27` runner,
with the same macOS 27 SDK as the local build. AppKit behaves differently by SDK version, so this
way the app is distributed with the look that was checked locally. The editor is built by running
`npm run build` (`editor/build.mjs`) in `editor/`, which writes `web/editor.js`. At the same time it
copies KaTeX's script, styles and woff2 fonts to `web/katex/`. KaTeX's styles list each font as
woff2, woff and ttf, in that order, and WKWebView uses the first, woff2, so the other two aren't
copied. It also writes the licenses of the packages bundled in `web/editor.js` and of KaTeX to
`web/THIRD_PARTY_LICENSES.txt`, because the MIT license requires the copyright notice and the
permission notice to be included in the copies that are distributed. These generated files are kept
in the repository, so Node isn't needed unless the editor is changed. The app's icon is
`icon/AppIcon.icns`, placed in `Contents/Resources` and named by `CFBundleIconFile` in Info.plist.
The .icon format of macOS 26 isn't used, because it must be converted to Assets.car with Xcode's
actool. The icon follows Apple's grid (a rounded square of 824 px in the middle of 1024 px), and the
inside of the rounded square is opaque. If the inside were see-through, macOS 26 would shrink the
icon and put it on a gray plate.

```
notepanel/
├── Package.swift
├── Sources/
│   ├── Notepanel/          # App.swift, PanelController.swift, NotePanel.swift, SwitcherWindow.swift,
│   │                       # TitleBar.swift, TitleBarViews.swift, Backdrop.swift, PanelPlacement.swift,
│   │                       # HotKeys.swift, EditorBridge.swift, Prefs.swift, Settings.swift,
│   │                       # ShortcutRecorder.swift, KeysWindow.swift, WelcomeNote.swift
│   ├── NotepanelCore/      # NoteStore.swift, Logic.swift
│   └── NotepanelChecks/    # main.swift (swift run NotepanelChecks)
├── web/                    # index.html, style.css, editor.js, katex/, THIRD_PARTY_LICENSES.txt (the last 3 are generated)
├── editor/                 # package.json, build.mjs, src/ (main.js and others), test/, smoke/
├── icon/                   # AppIcon.svg, AppIcon.icns (the latter is generated)
├── scripts/bundle.sh
└── docs/                   # design.md, history.md, switcher.md, releasing.md (in Japanese: *.ja.md), img/
```

## 11. Decisions

1. Where notes are kept: not shared with tinycast. The default is
   `~/Library/Application Support/notepanel/Notes`, and the data folder (the parent of `Notes`) can
   be changed in Settings. `docs/history.md` §10 has the decisions about the history.
2. The default hot key: ⌃⌘N (show and hide).
3. The app's name: notepanel.
4. ⌘+ / ⌘− change the setting for the note's text size by a command (they change the same value as
   the setting).
5. The size of everything but the note is a separate setting, and its default is 1.5 times that of
   v0.2.
