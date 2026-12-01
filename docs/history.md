# notepanel: design of note history

English | [日本語](history.ja.md)

- Status: implemented. §10 lists the decisions.
- Written: 2026-11-14
- Code: `c339216` of `kkensuke/notepanel`. Where this document says "current" or "now" about the
  implementation, it means the implementation at that commit, before note history was added.
- Terms: the "notepanel folder" in this document is the folder chosen under "Data folder" in
  Settings, and the same thing as the "data folder" in `docs/design.md`.
- Related: §5.3 (Notes and files), §5.7 (Saving), §5.8 (Settings), §5.9 (Bridge messages) and §6
  (Keys) of `docs/design.md`

## 1. Purpose and scope

Note history lets the user go back through a note's past states and take out the part that is
needed. It is meant for editing mistakes, such as wanting back a paragraph deleted yesterday.

Two things are out of scope.

- Protection against a failed or lost disk. That is left to Time Machine and cloud sync.
- Restoring, which replaces the note with a past version. The history view only copies (§4.4).

## 2. Current state and problems

The implementation before this design (`NoteStore.backUp`) works as follows.

- Right before a save overwrites a file, the file's contents are written to
  `~/Library/Application Support/notepanel/Backups/` as `<date and time> <name>.md`. The name is cut
  to its first 100 characters.
- This happens at most once every 10 minutes per note (`backupInterval`). The time of the last
  version is remembered in memory, in `lastBackup`. Empty files aren't kept. If a version can't be
  written, the save still goes on.
- At launch, versions whose modification date is more than 30 days old are deleted (`pruneBackups`).
- "Open Backups Folder" in the menu bar icon's menu opens the folder in Finder.

Two points of this are good design and are kept.

- A version is made only when something has changed.
- A version is a plain `.md` file, which can be read from outside the app too.

There are five problems.

1. The versions of all notes sit in one folder, by note name. When a name changes to follow the
   first line, the versions of one note are scattered under different names.
2. Every version from the last 30 days stays, 10 minutes apart, and past 30 days they are all
   deleted. Older versions could be sparser, yet the spacing is the same throughout.
3. Thinning runs only at launch. The app stays running, so thinning may not run for weeks.
4. The only way to see a version is to look for it in Finder.
5. Where versions are kept is fixed, and only the notes folder can be changed. This has two results.
   - Versions can't be kept in a cloud folder.
   - With more than one notes folder in use, the versions of notes with the same name (say, "Todo"
     in folders X and Y) get mixed.

## 3. Criteria

How versions are stored, where they are stored and how they are shown can be decided independently,
so each has its own criteria.

Table 1: Criteria

| Subject | Criterion | What it asks |
|---|---|---|
| How versions are stored | Reliability | Whether versions can be damaged or lost. Whether one damaged version affects the others |
| | Simplicity | The amount of code, the number of dependencies, the fit with the existing structure (`NoteStore`, `Logic.swift`, `NotepanelChecks`), and how easy it is to test |
| | Size | The disk space used |
| | Transparency | Whether versions can be read from outside the app (Finder, grep, Quick Look) |
| | Performance | Whether it slows the autosave that runs every 300 ms |
| Where versions are stored | Simple settings | The number of settings, and how easy their meaning is to understand |
| | Fit with the principles | Whether the principle of writing nothing in the notes folder (`docs/design.md` §5.3, §5.4) holds |
| | Location | Whether the history can also be in a cloud folder. Whether any existing folder can be the notes folder as it is |
| | Following | Whether the history comes along when the notes folder is moved or synced |
| | Separation | Whether histories stay unmixed when more than one notes folder is used |
| | Compatibility | Whether the current settings can be used as they are |
| How versions are shown | Findability | How many steps it takes to reach the version that is wanted |
| | Safety | Whether a mistaken action leaves the current note unchanged |

## 4. Options considered and conclusions

In the tables of this section, ◎ means very good, ○ good, △ fair and × poor.

### 4.1 How versions are stored: keep full copies

Table 2: Comparison of ways to store versions

| Criterion | Full copies (current) | Chain of diffs | Automatic git commits | macOS versions (`NSFileVersion`) |
|---|---|---|---|---|
| Reliability | ◎ Each version stands alone | △ If one in the middle is damaged, nothing after it can be brought back | ○ Robust, but it relies on an outside mechanism | △ See the note below |
| Simplicity | ◎ Already there | × Diffs must be made and applied, and combined when thinning | × A process must be started. Thinning needs history rewritten | △ The API is small, but its behavior is poorly documented and hard to verify |
| Size | ○ Small enough once thinned (§5.3) | ◎ | ◎ | ◎ (managed by the OS) |
| Transparency | ◎ Plain `.md` files | × A format of its own | ○ Readable by those who can use git | × Almost invisible from outside the app |
| Performance | ◎ Only writes a small file once in 10 minutes | ○ | △ Starts a process for every commit | ○ |

Note: `NSFileVersion` keeps versions in a hidden folder, `.DocumentRevisions-V100`, on the same
volume as the document. So versions aren't kept on file systems that aren't native to macOS, such as
ExFAT, or on network volumes connected by AFP, SMB or NFS. Versions are also lost when a file moves
to another volume (see Sources). notepanel lets the user choose the folder where notes are kept, so
this limit doesn't suit it.

Conclusion: keep full copies. Thinning keeps the size down (§5.3). The size never gets large enough
to be worth packing with diffs.

### 4.2 When versions are made: only on a change

No snapshots are made on a schedule, such as every hour. The current way, a version only when the
note has changed, adds no versions for notes that aren't edited, and needs no removal of duplicates.
The spacing proposed at first, an hour, a day and a week, is achieved as the buckets of thinning
(§5.3).

### 4.3 Where versions are stored: choose a notepanel folder

Table 3: Comparison of places to store versions

| Criterion | A: fixed in App Support (current) | B: choose a history folder separately too | C: choose a notepanel folder, with Notes and History in it | D: a hidden folder inside the notes folder |
|---|---|---|---|---|
| Number of settings | 1 | 2 | 1 | 1 |
| Fit with the principles | ◎ | ◎ | ◎ | × Writes a hidden folder in the notes folder |
| The history can be in the cloud too | × | ◎ | ◎ | ◎ |
| Any folder can be the notes folder | ◎ | ◎ | × Only the `Notes` in it | ◎ |
| Following | × | △ The user moves the two | ◎ | ◎ |
| Separation | △ Needs code that keeps the folders apart | △ Mixed if the history folder isn't switched too | ◎ | ◎ |
| Compatibility | ◎ | ◎ | × The setting's meaning changes (no effect with the default) | ◎ |
| Code | Small | Medium (more settings) | Small | Smallest |

Conclusion: C. A notepanel folder is chosen in Settings, and holds the notes (`Notes`) and the
history (`History`).

- It meets the wish to keep the history in the cloud. The notes and the history always switch as a
  pair, so the problems of following and separation don't arise.
- The principle of writing nothing in the notes folder holds. The history isn't a hidden folder and
  shows in Finder as usual. Even if the notes folder is under git, nothing needs adding to
  `.gitignore`.
- It has two costs, both small.
  - Not any folder can be the notes folder as it is. But notepanel's policy is not to share its
    folder with other tools, so this rarely matters.
  - The current setting's meaning changes. But the default layout
    (`~/Library/Application Support/notepanel/Notes`) stays the same on disk, so only users who have
    changed the notes folder are affected (§6).

How this was decided: partway through the discussion, D was favored. But the drawback held against
C, that the folder chosen and the notes folder are different things, came from picturing `~/Dropbox`
itself chosen as the parent. If a folder of its own such as `~/Dropbox/notepanel` is chosen, the
drawback doesn't apply. So the choice was changed to C.

### 4.4 How versions are shown: a history view that only copies

Table 4: Comparison of ways to show versions

| Option | Findability | Safety | Code |
|---|---|---|---|
| Finder only (current) | × Search by name and date | ◎ | None |
| A history view that can restore | ◎ | △ After a mistaken restore, the user can't tell what the current state is, and panics | Medium (the current text must be kept as a version before a restore, and the text replaced) |
| A history view that only copies | ◎ | ◎ No path changes the note | Small |

Conclusion: a history view that only copies. To bring a whole version back: copy all of it → Esc →
⌘A ⌘V. Every step is in sight, and ⌘Z undoes it.

### 4.5 Retention period: chosen in Settings, saved in the notepanel folder

The retention period, which is where the tier that keeps one version a week ends, is chosen in
Settings from one year and forever. The default is forever.

Making it a setting raises two concerns, which are handled as follows.

- Shortening the period deletes old versions for good. → Shortening it asks for confirmation, and
  deletes only when the user agrees (§5.6).
- If several Macs use the same notepanel folder with different periods, the Mac with the shorter
  period deletes old versions, and the deletions sync. → The period is saved in `settings.json` in
  the notepanel folder, not as a per-Mac setting (`UserDefaults`). This way the setting syncs with
  the folder.

When `settings.json` can't be read (the file is missing, is damaged, or holds an unknown value), the
period is taken as forever. A failed read never errs toward deleting versions.

### 4.6 Devices that keep the code simple

Each of the devices taken adds one rule that is easy to understand, and in exchange removes other
code or limits.

Table 5: Devices taken

| Device | What it adds | What it removes | Section |
|---|---|---|---|
| Setting old history aside | When a note takes a new name, an old history folder of that name is renamed `(old …)` | Versions of a deleted note mixing with those of a new note of the same name. Special handling when a note is moved to the Trash (which is why "Put Back" reconnects the history) | §5.4 |
| Using the versions' file names as the record of when the last version was made | Before a version is made, the date of the newest version in that note's folder is looked at | `lastBackup` in memory, carrying it over on a rename (which also removes the current bug of missing it when the user renames a note), and resetting it in `setFolder`. An extra version right after a restart. Making a version on top of one that another Mac made a moment ago, by ignoring it | §5.2 |
| Writing a version's date with its offset from UTC, and using fixed-length buckets in UTC for thinning | An offset such as `+0900` in the file name | Working out buckets with `Calendar`, and tests that cross daylight saving time. Version dates and buckets that disagree between Macs in different time zones (a laptop on a trip, say) | §5.2, §5.3 |

Three others were considered and not taken.

- Write a version on every save and let thinning reduce them (which removes the interval check). A
  save can happen every 300 ms, and each one would create and delete a file, which is a heavy load
  on cloud sync.
- Thin the versions of all notes at launch too (which removes the delay in applying a period
  shortened on another Mac). Every launch would read every folder. Even with the delay the result is
  the same in the end, so this isn't needed.
- Keep one version for each time a note is open (which removes the interval by the clock). A long
  stretch of writing would leave no states from partway through.

## 5. Specification

### 5.1 Folder layout

```
<notepanel folder>/            ~/Library/Application Support/notepanel by default
├── Notes/                     the notes (*.md)
├── History/                   the versions
│   └── <note name>/
│       ├── 2026-11-14 203000 +0900.md
│       └── 2026-11-14 191500 +0900.md
└── settings.json              the retention period (§5.6); made when the period is changed
```

- The notepanel folder is chosen in Settings (§5.6). With the default, the notes stay where they are
  now.
- `Notes` and `History` are made if they don't exist.
- As before, only notes are written to `Notes`. `NoteStore.list()` looks only directly inside
  `Notes`, so `History` never shows as a note.
- The folders under `History` are named after their notes. The history of a note that no longer
  exists is set aside, renamed `<name> (old <date and time>)`, the next time the same name is used
  (§5.4).
- With the notepanel folder in a cloud folder, the notes, the history and the retention period sync
  together.

### 5.2 Making versions

- When a version is made, the interval (at least 10 minutes), keeping no empty files, and saving
  even when a version fails are the same as now (§2).
- The interval is measured from the date of the newest version in the note's history folder.
  `lastBackup` in memory is removed (§4.6).
  - The same rule holds after a restart, after a rename (the folder moves as a whole), and when
    another Mac has made a version.
  - A save that makes no version reads the folder only once. A save that makes one reads it once
    more, for thinning (§5.3). The folder holds a few hundred files at most, so this doesn't slow
    the save that runs every 300 ms.
- A version goes to `History/<note name>/<date and time>.md`.
  - `<date and time>` is `yyyy-MM-dd HHmmss Z`: the local time and its offset from UTC (for example,
    `2026-11-14 203000 +0900`). With the offset, a Mac in another time zone reads the same moment.
    If a file of that name exists, ` 2`, ` 3` and so on are added (`makeUniqueName`).
  - The note's name is used only as the folder's name, so cutting it to its first 100 characters is
    no longer needed.
- A version's date is read from its file name. The modification date isn't used, because syncing or
  copying can change it.
- A file whose name can't be read as a date, such as one the user put there, doesn't show in the
  history view and isn't deleted by thinning.

### 5.3 Thinning

Table 6: Versions kept

| Age of a version | Versions kept | Most there can be (roughly) |
|---|---|---|
| Up to 1 hour | All (at least 10 minutes apart) | 6 |
| 1 hour to 1 day | The newest in each hour | 24 |
| 1 day to 1 week | The newest in each day | 7 |
| 1 week to the end of the retention period | The newest in each week | 53 with one year; with forever, 53 more each year |
| Older than the retention period | Deleted (none with forever) | 0 |

- The buckets have fixed lengths (1 hour, 1 day, 1 week) counted from January 1, 1970 in UTC (§4.6).
  - Every Mac keeps the same versions, whatever its time zone or daylight saving time.
  - In Japan time a day's bucket starts at 9:00, but users don't see where the buckets start, so
    this is no problem.
  - Buckets counted back from now would keep different versions each time thinning runs. With fixed
    buckets, thinning again never changes the result.
- Right after a version is written, only that note's versions are thinned. The retention period is
  read from `settings.json` each time, so a period changed on another Mac takes effect once it has
  synced.
- The pass over everything at launch (`pruneBackups`) and the 30-day rule are removed. The versions
  of all notes are thinned at once only when the retention period is shortened (§5.6). The folders
  set aside as `(old …)` (§5.4) are thinned then too.
- The thinning rule is a pure function in `Logic.swift`. A `limit` of `nil` means forever.

```swift
/// The versions to keep: all from the last hour, then the newest in each hour for a day,
/// in each day for a week, and in each week until `limit` (nil keeps them all).
public func versionsToKeep(_ dates: [Date], now: Date, limit: TimeInterval?) -> Set<Date> {
    let hour: TimeInterval = 60 * 60, day = 24 * hour, week = 7 * day
    var kept = Set<Date>(), buckets = Set<[TimeInterval]>()
    for date in dates.sorted(by: >) {
        let size: TimeInterval
        switch now.timeIntervalSince(date) {
        case ..<hour: kept.insert(date); continue
        case ..<day: size = hour
        case ..<week: size = day
        case ..<(limit ?? .infinity): size = week
        default: continue
        }
        // Fixed lengths from 1970 in UTC, so every Mac keeps the same versions in any time zone.
        let bucket = [size, (date.timeIntervalSince1970 / size).rounded(.down)]
        if buckets.insert(bucket).inserted { kept.insert(date) }
    }
    return kept
}
```

A rough size: a 10 KB note edited every day adds less than 1 MB of versions a year (with one year,
the total levels off at about 90 versions). As it is now, by contrast, editing 4 hours a day leaves
720 versions (about 7 MB) after 30 days, and nothing from before those 30 days can be brought back.

### 5.4 Renaming, conflict copies and deleting

A note's history is looked up in the folder that has the note's name (`History/<note name>`). So the
history folder's name is kept the same as the note's.

- Renaming: `NoteStore.move` moves `History/<old name>` to `History/<new name>` along with the
  note's file.
  - Both a rename by the user (`rename(_:to:)`) and following the first line (`renameToFirstLine`)
    go through `move`, so only this one place needs to change.
  - Order: the note's file moves first. Once that has worked, old history is set aside (below) and
    the history folder moves. If the note's file can't be moved, the history isn't touched.
  - The interval between versions is measured from the history folder (§5.2), so moving the folder
    carries the interval check along. Carrying `lastBackup` over, as is done now (only in
    `renameToFirstLine`, and missed when the user renames a note), is no longer needed.
- Setting old history aside: when a note takes a new name and `History/<new name>` already exists,
  that folder is first renamed `<name> (old yyyy-MM-dd HHmm)`.
  - A note takes a new name in three places: creating a note (`create`), renaming and following the
    first line (both in `move`), and saving to a conflict copy (`flush`).
  - Why setting it aside is safe: no two notes in `Notes` have the same name. So a history folder
    that has the new name is always what is left of a note that no longer exists (deleted in the
    app, deleted in Finder, renamed in Finder, and so on).
  - The date is when the folder was set aside, in local time, and its format follows the existing
    `conflictName` (`<name> (conflict 2026-11-07 1530)`). If the name is taken, ` 2`, ` 3` and so on
    are added (`makeUniqueName`).
  - A rename that changes only the case (`todo` → `Todo`) sets nothing aside. On a case-insensitive
    volume, `History/todo` and `History/Todo` are the same folder, so setting it aside would move
    the note's own history out of the way. Whether the two history folders are the same is checked
    the way `isSameFile` checks for `rename(_:to:)` (`isSameItem`).
  - If setting aside fails, creating or renaming the note still goes on. The versions then mix, but
    none are lost. This is the same thinking as saving even when a version can't be written.
  - Folders that were set aside are for looking at in Finder ("Open History Folder"). They don't
    show in the history view.
- Saving to a conflict copy: the note saved under the other name is treated as a new note, and the
  history under the original name isn't moved.
- Moving to the Trash: the history folder stays under the same name. So a note brought back from the
  Trash with Finder's "Put Back" still has its history, until the same name is used again. The
  versions of a deleted note can be taken from "Open History Folder" in the menu.

### 5.5 The history view

- Opening and closing: ⌘Y, or a click on the save icon left of the note's name (`docs/design.md`
  §5.2). The view covers the whole panel. While it is open, the note is only out of sight, and
  nothing about it changes. The switcher (⌘P) is in a window of its own outside the panel, so both
  can be open at once.
- What it shows: the open note's versions, newest first.
- Layout: the list of versions at the top, and the text of the selected version below it. The text
  is shown read-only in a `<pre>`, in the same font and text size as the note.
- A row of the list has the date and time, and a button that copies the whole text.
  - The button has the same icon as a link's Copy button, and turns into ✓ for 1.5 seconds when
    pressed.
  - The date and time are in the language of the UI, English. Examples: "Today 14:20", "Yesterday
    9:05", "Nov 3, 14:20". A version from another year has the year in place of the time, as in "Nov
    3, 2025". The function that formats them is in `editor/src/logic.js`.
- With no versions at all, the view says "No earlier versions".
- The history view has no path that changes the note.
- Passing the data: on ⌘Y, Swift reads the versions and sends them all to JS, text included.
  shortcut: if what is sent gets heavy for a note with many versions or a large note, read only the
  selected version instead.

Table 7: Keys in the history view

| Key | What it does |
|---|---|
| ↑ / ↓ | Select a version |
| ↩ | Copies the whole text of the selected version |
| ⌘A | Selects all of the text only (not the list) |
| ⌘C | Copies what is selected in the text |
| Esc / ⌘Y | Closes the view and goes back to the note |

### 5.6 Settings

**Data folder**

- The heading "Notes folder" becomes "Data folder", and this is where the notepanel folder is
  chosen. "Use Default" and "Choose…" stay as they are.
- Only the chosen path is shown, not the paths of `Notes` and `History` inside it. Nothing detects
  the case where an existing Notes folder itself is chosen by mistake, which makes a `Notes/Notes`.
- The setting's key changes from `folder` to a new key, `dataFolder`. The default is
  `~/Library/Application Support/notepanel` (§6).
- When the folder is switched, `NoteStore.setFolder` changes the notes folder, the history folder
  and the place of `settings.json` together. As it is now, `backups` is a `let`, so only the notes
  folder changes.

**Keep history**

- The Data folder section gets a menu for choosing the retention period, "Keep history". Its choices
  are "For 1 year" and "Forever", and the default is "Forever".
- The value is saved in `<notepanel folder>/settings.json` as `{"keepHistory": "1 year"}` or
  `{"keepHistory": "forever"}`. It isn't put in `UserDefaults` (§4.5). With no file, the period is
  taken as "Forever", and the file is first made when the period is changed.
- `settings.json` is read again and shown when Settings opens and when the notepanel folder is
  switched.
- Changing from "Forever" to "For 1 year" asks for the following confirmation.
  - Text: "Delete versions older than 1 year?" and "This deletes them for every note in this data
    folder. You can’t undo this."
  - Buttons: "Delete" (`hasDestructiveAction`) and "Cancel". This can't be undone, so the default
    button (↩) is "Cancel". This differs from the confirmation for moving a note to the Trash, whose
    default button is the one that goes ahead.
  - On "Delete", `settings.json` is written, and then the versions of all notes are thinned at once.
    If `settings.json` can't be written, the menu goes back to what it was and nothing is deleted.
  - On "Cancel", the menu goes back to what it was.
- Changing from "For 1 year" to "Forever" writes `settings.json` without asking. Versions that are
  already deleted don't come back.

### 5.7 Menu

"Open Backups Folder" becomes "Open History Folder", and opens `History` in the notepanel folder in
use, making it if it doesn't exist. It is for finding the versions of notes that were deleted or
were renamed in Finder, including those set aside as `(old …)`.

### 5.8 Bridge messages

Table 8: Messages added or changed

| Direction | Name | Contents |
|---|---|---|
| Swift→JS | `history` | `{id, versions: [{date, text}]}`: opens the history view, or closes it if it is open (as `switcher` does for the switcher). `date` is an ISO 8601 string |
| JS→Swift | `copy` | The existing message, used as it is |
| JS→Swift | `historyShown` | `{shown}`: whether the view has opened or closed. Used for how the save icon looks |

### 5.9 Keys

- ⌘Y is added to `panel.commands` in `PanelController`. `NotePanel.takes` looks at `commands`, so
  Settings no longer lets ⌘Y be assigned to a shortcut.
- In CodeMirror's keymap for macOS, redo is ⇧⌘Z and ⌘Y isn't used (checked in the bundled
  `web/editor.js`).
- The list of keys (`KeysWindow`) gets a row for ⌘Y, and the keys of Table 7.

## 6. Migration

- The 30-day rule, `pruneBackups` and `Prefs.backups` are removed.
- The old `Backups/` stays. The new code doesn't read it, and nothing is written to move its
  contents to `History` or to delete them. They aren't moved because the old versions are filed by
  note name, and names change to follow the first line, so versions can't be reliably matched to
  their notes. Users who don't need it delete it by hand.
- No migration code is written for the `folder` setting.
  - With the default folder, there is nothing to do (the notes stay where they are).
  - For users who had changed the notes folder, the app opens with the default notepanel folder
    after the update. They choose a notepanel folder again and move their notes into its `Notes/`.
    The original notes stay where they were, and none are lost.
  - The release notes say all of this.
- The Homebrew cask: `History` and `settings.json` of the default notepanel folder are added to the
  `zap` of the cask that `.github/workflows/release.yml` writes. The old `Backups` stays in it too.
  A notepanel folder anywhere other than the default place is left out of `zap`, as the notes are.
- The documents are updated: `docs/design.md` (the menu in §5.1, §5.3, §5.7, the table in §5.8,
  §5.9, §6 and §8), and `README.md` and `README.ja.md` (the description of backups, the menu, and
  uninstalling).

## 7. Files changed

This section names the files as they were when this design was implemented. Table 2 of
`docs/design.md` has how the files have been split since.

Table 9: Files changed

| File | Change |
|---|---|
| `Sources/NotepanelCore/Logic.swift` | Adds `versionsToKeep`, the functions that make a version's file name from a date (with its offset from UTC) and read a name back as a date, and the function that reads the value in `settings.json` as a retention period |
| `Sources/NotepanelCore/NoteStore.swift` | Takes the notepanel folder and works out the places of `Notes`, `History` and `settings.json` from it. Keeps versions in a folder for each note, measures the interval between versions from the newest version in that folder, and thins right after writing a version. Removes `lastBackup`. Moves the history folder in `move`. Sets an old history folder aside when a note takes a new name (`create`, `move`, saving to a conflict copy). Changes the three places together in `setFolder`. Adds reading and writing the retention period, and thinning the versions of all notes at once. Adds a method that returns a note's versions with their text. Removes `pruneBackups` |
| `Sources/Notepanel/Settings.swift` | Adds `Prefs.dataFolder`, which replaces `Prefs.folder` and `Prefs.backups`. Changes the heading and the key of Data folder. Adds the Keep history menu and its confirmation |
| `Sources/Notepanel/App.swift` | Updates how `NoteStore` is created, and the `setFolder` call on a change of settings. Changes the menu item |
| `Sources/Notepanel/PanelController.swift` | Reads the versions on ⌘Y and sends `history` |
| `Sources/Notepanel/KeysWindow.swift` | Adds ⌘Y and the history view's keys |
| `editor/src/main.js`, `editor/src/logic.js` | Add the history view (the list, the text, copying, the keys) and the function that formats dates |
| `web/index.html`, `web/style.css` | Add the history view's elements and look. Its rows reuse the look of the switcher's rows |
| `Sources/NotepanelChecks/main.swift`, `editor/test/logic.test.js`, `editor/smoke/browser.mjs` | Tests (§8). The 10 existing places that create a `NoteStore` are updated too |
| `.github/workflows/release.yml` | The cask's `zap` (§6) |
| `docs/design.md`, `README.md`, `README.ja.md` | As in §6 |

## 8. Tests

`NotepanelChecks` checks the following.

- `versionsToKeep`:
  - In each bucket of each tier, only the newest version stays.
  - With a `limit` of one year, versions older than a year go; with `nil`, one a week stays for
    good.
  - Applied again to its own result, it changes nothing.
- Version file names: a name written in one time zone reads as the same moment with another time
  zone as the default. A name with ` 2` at the end can be read too.
- Reading the retention period: a missing `settings.json`, a damaged one, and one with an unknown
  value all give forever.
- Versions are written to `History/<note name>/`. No version is kept of an empty note. No new
  version is made within the interval (existing tests are rewritten). The interval check holds after
  the `NoteStore` is created again (which stands for a restart) and after a rename.
- The history folder moves both on a rename by the user and on following the first line.
- Setting old history aside:
  - Creating a note with the name of a deleted one sets the old history folder aside as
    `<name> (old …)`, and the new note's versions start in an empty folder.
  - If an old history folder is where a rename goes, it is set aside before the move.
  - A rename that changes only the case doesn't set the note's own history aside.
  - Moving a note to the Trash doesn't change its history folder's name.
- A file whose name can't be read as a date isn't listed, and thinning doesn't delete it.
- Thinning the versions of all notes at once applies the rule to every note's folder.
- After `setFolder`, versions and `settings.json` are read and written in the new notepanel folder.

`editor/test/logic.test.js` checks the function that formats dates (Today, Yesterday, the same year,
an earlier year).

`editor/smoke/browser.mjs` (headless Chrome) checks the history view: that ⌘Y opens it and the note
goes out of sight; selecting with ↑↓; copying with ↩ and with a row's button; that ⌘A selects only
the text; that Esc closes it with the note unchanged; what shows with no versions; and that ⌘Y and
opening another note close it, while the switcher's marks don't.

## 9. Known limits

- When a note is renamed in Finder, its versions stay in the folder with the old name, cut off from
  the note. The next time the old name is used, they are set aside as `(old …)`. In both cases the
  versions aren't deleted, and can be seen from "Open History Folder".
- The date in `(old …)` is when the folder was set aside, not when the note was deleted. Roughly
  when the note was last edited can be told from the file name of the newest version in the folder.
- With several Macs using the same notepanel folder:
  - If the history folder of a note made on another Mac syncs before the note itself, that note's
    history may be taken for old leftovers and set aside as `(old …)`.
  - When the retention period is shortened, that Mac thins the versions of all notes at once. The
    other Macs thin each note's versions the next time they make a version of it. The rule is the
    same on all of them, so the results agree.
- Copying part of the text in the history view needs selecting it with the mouse, because the text
  is shown in a `<pre>`. If selecting with the keyboard comes to be wanted, replace it with a
  read-only CodeMirror.
- Deleting the notepanel folder deletes the history with it. Protecting against a failed disk is the
  job of Time Machine and the like (§1).
- Not checked: what happens when iCloud Drive's "Optimize Mac Storage" removes version files or
  `settings.json` from local storage. They shouldn't be readable until they are downloaded. An
  unreadable `settings.json` is taken as forever, so this doesn't err toward deleting versions.

## 10. Decisions

Table 10: Decisions

| # | Matter | Decision |
|---|---|---|
| 1 | How versions are stored | Keep full copies (§4.1) |
| 2 | When versions are made | Only on a change. No snapshots on a schedule (§4.2) |
| 3 | Where versions are stored | Choose a notepanel folder, with `Notes` and `History` in it (§4.3) |
| 4 | What the history view can do | Copy only. No restore (§4.4) |
| 5 | The 30-day rule | Removed, and replaced by the rule of §5.3 |
| 6 | Retention period | Chosen in Settings from "For 1 year" and "Forever". The default is "Forever" (§4.5) |
| 7 | Where the retention period is saved | `settings.json` in the notepanel folder (§4.5, §5.6) |
| 8 | How the history view shows the text | `<pre>` (§5.5) |
| 9 | Migration from the `folder` setting | No migration code. The release notes say what to do (§6) |
| 10 | The old `Backups/` | Stays. Users who don't need it delete it by hand (§6) |
| 11 | The key that opens the history view | ⌘Y (§5.9) |
| 12 | The history folder's name | `History` (§5.1) |
| 13 | The heading in Settings | "Data folder" (§5.6) |
| 14 | The history of a note that no longer exists | Not renamed when the note is moved to the Trash. Set aside, renamed `<name> (old <date and time>)`, the next time the same name is used (§5.4) |
| 15 | Checking the interval between versions | Measured from the date of the newest version in the history folder. `lastBackup` is removed (§4.6, §5.2) |
| 16 | Version dates and thinning buckets | The file name has the offset from UTC. The buckets have fixed lengths in UTC (§4.6, §5.2, §5.3) |

## Sources

- [Using macOS versions beyond local volumes – The Eclectic Light
  Company](https://eclecticlight.co/2022/08/08/using-macos-versions-beyond-local-volumes/)
- [A short history of versions – The Eclectic Light
  Company](https://eclecticlight.co/2024/04/04/a-short-history-of-versions/)
- [Apple Support: "The document … is on a volume that does not support permanent version
  storage"](https://support.apple.com/en-sa/101075)
