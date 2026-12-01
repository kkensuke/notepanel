# notepanel

English | [日本語](README.ja.md)

A floating notepad for macOS. Press `Ctrl+Cmd+N` in any app, even one in full screen, and a
note panel appears on top of it. Edits (like VS Code), press `Ctrl+Cmd+N` again (or `Cmd+W`, `Esc`), and you're back in the app you were
using.

Each note is a plain Markdown file in a folder you choose, so you can also open your notes in any
other editor, sync them or back them up as you like.

<img src="docs/img/note.png" width="480"
     alt="A note with Markdown marks, a code block's Copy button, and math typeset under the cursor">

## Features

- **Opens over everything.** The panel floats above other windows, full-screen apps included, on
  every Space. Hiding it gives the focus back to the app you were in.
- **Small and light.** The app is about 3.5 MB.
- **Edits like VS Code.** The editor is CodeMirror 6 with VS Code's keys: multiple cursors,
  rectangular selection, and moving and copying lines. It also highlights Markdown, continues
  lists when you press `Return`, and adds or removes bold, italic and other marks with `Cmd+B`,
  `Cmd+I` and the like.
- **Shows math.** With the cursor in `$…$`, `$$…$$` or a LaTeX display such as `\begin{align}`, the
  math shows under it, typeset by KaTeX. The note stays as you wrote it.
- **Plain files.** Each note is a `.md` file named after its first line.
- **Hard to lose text.** It saves as you type, never overwrites a file another app changed, and
  keeps earlier versions of each note, which `Cmd+Y` shows.

  <img src="docs/img/history.png" width="483"
       alt="A note's earlier versions, newest first, with the chosen version's text below them">

- **Quick to switch notes.** `Cmd+P` lists your notes at the panel's left and shows each one
  beside the list as you go through them. `Cmd+F` searches the names and text of your notes
  there, and lists each match. `Ctrl+Tab` goes to the next note. Pinned notes come
  first, in the order you give them, and `Cmd+1` to `Cmd+9` open them.

  <img src="docs/img/search.png" width="680"
       alt="A search at the panel's left listing each note's matching lines, with the matches marked in the open note">

## Install

You need macOS 14 Sonoma or later. Install notepanel with [Homebrew](https://brew.sh):

```sh
brew install kkensuke/tap/notepanel
open /Applications/notepanel.app
```

The app is signed ad hoc, not notarized by Apple, so macOS would refuse to open it; Homebrew
removes its quarantine flag after installing it.

notepanel lives in the menu bar, as a note icon, and has no Dock icon. The shortcut needs no
Accessibility permission. To start notepanel when you log in, turn on **Open at login** in Settings.
The first time, the panel opens on a note, Welcome to notepanel, where you can try the basic
formatting and see the main keys. Delete it when you're done.

To update, run `brew upgrade notepanel`. It quits notepanel first, so open it again afterwards.

### Building it yourself

You need Swift 5.10 or later. The Command Line Tools are enough (`xcode-select --install`); you
don't need Xcode.

```sh
git clone https://github.com/kkensuke/notepanel.git
cd notepanel
scripts/bundle.sh                         # builds build/notepanel.app
cp -R build/notepanel.app /Applications/
open /Applications/notepanel.app
```

To update, run `git pull` and `scripts/bundle.sh` again, quit notepanel (`Cmd+Q` in the
panel), copy the new app to `/Applications`, and open it.

## Using it

- **Show and hide.** Press `Ctrl+Cmd+N`, or choose Show Notes in the menu bar icon's menu.
  `Esc` or `Cmd+W` hides the panel.
- **Notes.** `Cmd+N` starts a new note. `Cmd+P`, or the list button at the left of the title
  bar, opens the switcher at the panel's left: a list of your notes, with the open one chosen.
  `Up` and `Down` show each note beside the list, and `Return` or `Esc` closes the switcher on
  the note in sight. Each row has a pin button and a trash button. Drag the switcher's left
  edge to change its width.
- **Search.** `Cmd+F` opens the switcher with the cursor in its search field. A note is found if
  it has every word you type, in its name or in its text; capitals and full-width letters match
  plain ones. Each note found is listed by name, over its matches, each shown on its line; a line
  with two matches is listed twice. The open note comes first, and its matches are marked in it
  as you type, so this is also how you find in one note. `Return` goes to the first line in the list, and `Up` and `Down` go on
  from there, each line shown in its note. With text selected in the note, `Cmd+F` searches for
  it at once. In the search field, `Up` and `Down` bring back your earlier searches. If the
  search shortcut brought the panel up, `Esc` in the switcher hides it again.
- **Earlier versions.** `Cmd+Y`, or a click on the icon left of the note's name, lists the note's
  earlier versions, newest first, with the chosen one's text below. `Return` or a row's button
  copies a whole version; to copy part of one, select it and press `Cmd+C`. Nothing there changes
  the note: to go back to a version, copy it, press `Esc`, and paste it over the note.
- **Pinned notes.** Pinned notes come first in the switcher and when you go through notes with
  `Ctrl+Tab`. `Cmd+1` to `Cmd+9` open the first to ninth pinned note; the switcher shows each
  one's key next to its pin. To change their order, drag a row by that key, or press `Option+Up`
  and `Option+Down`, while the search field is empty.
- **Names.** A note is named after its first line: `# Shopping list` is saved as
  `Shopping list.md`. If another note has that name, a number is added. To choose a name yourself,
  click the name in the title bar; from then on the name stays as you set it.
- **Links.** Cmd-click a link to open it. Pointing at a link shows two buttons on its first
  characters: one opens it, the other copies the URL.
- **Copying code.** Pointing at a block between ` ``` ` fences or `:::` lines shows a Copy button
  on the opening fence, which copies what's between the fences.
- **Math.** With the cursor in or next to math, the math shows typeset under it, or over it where
  there's no room under. Pointing at math shows it at once, and a display shows on pointing at any
  of its lines, as a code block's Copy button does. Math in a link's text shows only with the cursor.
  Nothing in the note changes.
  Math is `$…$` or `\(…\)` in a line, `$$…$$` or `\[…\]` over any lines, or one of LaTeX's displays
  with nothing around it: `equation`, `align`, `alignat` or `gather`, with or without `*`, so an
  equation pasted from LaTeX shows as it is; its `\label` shows nothing. Other dollars stay text:
  `$…$` is math only with no space after the first `$` or before the last, and no digit after the
  last, so `$5 and $10` isn't math. Neither is `\$`, or a dollar in code. `$$…$$` and a display end
  at a blank line, closed or not. `\(…\)` and `\[…\]` are math only when closed; in Markdown they
  also write plain brackets, so `\[1\]` shows as math too. If KaTeX can't read the math, the popup
  says what's wrong. The commands of LaTeX's physics package work as they do there, such as
  `\expval{A}{\psi}`, `\pdv{f}{x}{y}` and `\qty( )`. `\div` stays ÷: the divergence is
  `\divergence`.
- **Tasks.** Click the box of a task (`- [ ]` or `- [x]`) to tick or clear it. The box stays as
  text; `Cmd+Z` undoes the click.
- **Dropping files.** Drop a text file, such as a Markdown file, on the note to insert its text
  where you drop it. The file itself isn't opened or changed. Several files go in on separate
  lines, and files that aren't text are skipped. `Cmd+Z` undoes it.
- **Menu.** Click the menu bar icon for Show Notes, New Note, Search Notes, Settings, Keyboard
  Shortcuts, the history folder, notepanel on GitHub and Quit. An item that has a key in the panel
  shows it.
- **Keys.** `Shift+Cmd+/` in the panel lists all the keys. The list is also in Settings →
  Shortcuts and in the menu bar icon's menu.
- **Size.** The panel keeps the size you give it. `Cmd+Plus` and `Cmd+Minus` change the
  note's text size, and `Cmd+0` sets it to the default size for the display the panel is on
  (see Default place).
- **Default place.** `Ctrl+Cmd+M` moves the panel to its default place and size on the display
  with the pointer, which also brings it back if it ended up off the screen, and sets the note's
  text to its default size there. Pressed again before you move the panel, even after notepanel
  has quit, it goes back to where it was, with the text size it had. Each display has its own
  default. The standard one is the panel's first size, centered, with 14 pt text; to choose your
  own, put the panel where you want it on that display, give the text the size you want, and click
  **Use Current** in Settings.
- **Window managers.** While the panel or the switcher has the focus, notepanel is the active app,
  so a tool that places the focused window, such as Rectangle, places the panel. The switcher goes
  with it. At the display's left edge the panel leaves the switcher no room, and the switcher ends
  up off the display, so close it before placing the panel there.

## Settings

Open Settings with `Cmd+,` in the panel, or from the menu bar icon's menu.

<img src="docs/img/settings.png" width="360" alt="settings">

- **General:** the data folder, which holds your notes and their history, how long to keep
  history, the panel's default place, size and text size on the display it's on (for
  `Ctrl+Cmd+M`; **Reset** goes back to the standard one), the
  note font (one of the monospaced fonts on your Mac), the size of the interface text, the opacity
  of the panel's background, whether to show spaces, tabs and full-width spaces, how many spaces
  the Tab key indents by (2 or 4), whether the menu bar icon shows, and Open at login. The background opacity slider starts in the middle, at the default
  translucent background, which a short mark under the slider shows: move it left to see more of
  what's behind the panel, or right for a solid background. The text stays as it is.
- **Shortcuts:** the shortcuts that work from any app (show or hide notes, new note, search notes)
  and the ones that work in the panel (next and previous note, default place). Click a shortcut and
  press the keys. `Esc` cancels, and the × button removes the shortcut. While a shortcut differs
  from its default, the ↺ button puts the default back without recording it. So that a shortcut
  doesn't take keys you type with, one from any app needs Control or Option, or Shift and Command,
  and one in the panel needs Command or Control. Keys that another shortcut or the panel already
  uses aren't taken, and the field says why.

If you hide the menu bar icon, you can still reach Settings: press `Cmd+,` in the panel, or
open notepanel again from Finder or Spotlight.

## Your notes and their safety

- **Where they are.** Notes are kept in the `Notes` folder of notepanel's data folder, which is
  `~/Library/Application Support/notepanel` unless you choose another one in Settings, such as a
  folder that syncs. notepanel lists the `.md` files at the top of `Notes`, not in subfolders.
  Choosing another data folder doesn't move your notes: move them into its `Notes` folder.
- **Saving.** Text is saved 0.3 seconds after you stop typing, and at once when you hide the
  panel, switch notes or quit. The icon left of the note's name shows a dashed circle while the text
  isn't saved yet and a checked circle once it is. If a save fails, the icon turns into a red warning, the bottom
  of the panel says why, the text stays in notepanel, and quitting asks before it drops anything.
  Until the note is saved, it stays open: notepanel won't open or create another note, or move it to
  the Trash. If you choose another data folder, the note is saved there.
- **Changes from other apps.** notepanel reads a note again when you show the panel or open the
  note. If the file changed on disk while you had unsaved text, your text goes to a separate copy
  named `… (conflict date time).md`, and the file on disk is left alone.
- **History.** Before a save replaces a note, the earlier text is kept as a version in the data
  folder's `History`, in a folder named after the note, at most once every 10 minutes per note.
  All versions from the last hour stay, then the newest in each hour for a day, in each day for a
  week, and in each week after that: forever, or for a year if you choose so in Settings. A note's
  history follows it when notepanel renames it, and stays when the note goes to the Trash. If a
  new note later takes the name of one that's gone, the old history is renamed
  `… (old date time)`. Versions are plain text files named with the date and time.
- **Deleting.** Moving a note to the Trash asks first, and you can restore it from the Trash in
  Finder.
- **Other files.** notepanel won't open a file that isn't UTF-8 text, and leaves it unchanged.

## Keys

notepanel shows this list too: press `Shift+Cmd+/` in the panel.

In the panel, Settings and the list of keys:

| Key | Does |
|---|---|
| ⌘, / ⇧⌘/ | Open or close Settings / the list of keys |
| ⌘Q | Quit (it saves first, and asks if something couldn't be saved) |

In the panel:

| Key | Does |
|---|---|
| ⌘N / ⌘P / ⌘O | New note / switch notes / open the notes folder with this note selected |
| ⌘F | Find in this note and the others |
| ⌘Y | Earlier versions of this note |
| ⌃Tab / ⌃⇧Tab | Next / previous note, pinned notes first (change them in Settings) |
| ⌘1 … ⌘9 | Open the first … ninth pinned note |
| ⌘+ / ⌘− / ⌘0 | Bigger / smaller / default note text |
| ⌃⌘M | Panel to its default place, size and text size on the pointer's display; again, back to where it was (change it in Settings) |
| ⌘W, Esc | Hide (Esc first closes extra cursors, the switcher or earlier versions) |
| In the switcher's list: ↑↓, Return | Show the note beside the list, close the switcher on it |
| In the switcher's search field: Return, ↑↓ | Go to the first row of the list, bring back earlier / later searches |
| In the switcher: Tab, ⌘⌫ | From the search field to the list and back, move the chosen note to the Trash |
| In the switcher: ⌥↑ / ⌥↓ | Move a pinned note up / down (with the search field empty) |
| In earlier versions: ↑↓, Return, ⌘A, ⌘C | Choose, copy all of it, select all of it, copy the selection |

Editing:

| Key | Does |
|---|---|
| ⌘⌫ | Delete to where ⌘← goes (a list item keeps its "- "); at the start of a line, join it with the line above |
| ⌘← / ⌘→ | Start of the text (after the indentation and any "- ", "> " or "#"), then the line start / line end |
| ⌥↑ / ⌥↓, ⇧⌥↑ / ⇧⌥↓ | Move lines, copy lines |
| ⇧⌘K, ⌘L | Delete line, select line |
| ⌘Return / ⇧⌘Return | Insert a line below / above |
| ⌘D, ⇧⌘L, ⌥⌘↑ / ⌥⌘↓, ⌥-click | Multiple cursors |
| ⇧⌥-drag | Rectangular selection |
| ⌘B / ⌘I / ⇧⌘X / ⌘E | Bold / italic / strikethrough / code: puts `**`, `*`, `~~` or `` ` `` around the selection, or takes them away |
| ⌘K | Make the selection a link's text (a selected URL becomes its target) |
| ⌘-click | Open a link |
| Click `[ ]` / `[x]` | Tick / clear a task |

## Troubleshooting

- **`Ctrl+Cmd+N`, `Ctrl+Cmd+M` or another shortcut does nothing.** Another app may already use
  that shortcut. Choose another one in Settings → Shortcuts.
- **Pressing the keys while recording a shortcut does nothing.** Another app uses those keys as
  its own shortcut, even if that feature is turned off in the app. Remove the shortcut in that app,
  or, for a default such as `Ctrl+Cmd+N`, press the ↺ button next to the field.
- **I need an earlier version of a note.** Press `Cmd+Y` in the note, or click the icon left of its
  name. For a note that's gone, or one renamed in Finder, click the menu bar icon and choose
  Open History Folder: each note's versions are in a folder named after it.
- **Uninstalling.** Turn off Open at login, then run `brew uninstall notepanel`, which also quits
  notepanel. If you built the app yourself, quit notepanel and delete `/Applications/notepanel.app`.
  Its settings are removed with `defaults delete io.github.kkensuke.notepanel`. Unless you chose
  another data folder, `~/Library/Application Support/notepanel` holds your notes and their
  history: keep it, or move your notes out before deleting it.
  `brew uninstall --zap notepanel` removes the settings and the history there, but not the notes.

## Development

| Path | What it is |
|---|---|
| `Sources/Notepanel` | The app (AppKit): the panel, the menu bar icon, Settings |
| `Sources/NotepanelCore` | Reading and saving notes, with no UI |
| `editor/` | The editor page (CodeMirror 6), built into `web/editor.js` |
| `web/` | The page the panel shows in a web view |
| `icon/` | The app icon: `AppIcon.svg` and the `AppIcon.icns` made from it |
| `docs/design.md` | The design and the feature list (in Japanese) |
| `docs/history.md` | The design of note history (in Japanese) |
| `docs/switcher.md` | The design of the switcher (in Japanese) |
| `docs/releasing.md` | How to publish a release |

Node is needed only to change the editor page. `web/editor.js`, `web/katex` (KaTeX, which the page
loads when a note first shows math) and `web/THIRD_PARTY_LICENSES.txt`, the licenses of the packages
in the two, are kept in the repository:

```sh
cd editor
npm ci
npm run build   # writes ../web/editor.js, ../web/katex and ../web/THIRD_PARTY_LICENSES.txt
```

Tests:

```sh
swift run NotepanelChecks   # NotepanelCore: saving, conflicts, naming, history
cd editor && npm test       # editor helpers: search ranking, links, code blocks, math, line insertion, formatting, tasks, counts; the physics macros
cd editor && npm run smoke  # the editor page in headless Chrome, posing as a Mac
```

CI runs all three, and fails if `web/` isn't what `npm run build` makes.

`NotepanelChecks` is a plain executable of assertions rather than an XCTest target, because XCTest
comes only with Xcode. The smoke test needs Google Chrome; set `CHROME` to its binary if it isn't
in `/Applications`. To inspect the editor page in the running app, enable Safari's Develop menu;
notepanel's page is listed there.

## Credits

The editor is [CodeMirror 6](https://codemirror.net). Math is typeset by [KaTeX](https://katex.org).

## License

[MIT](LICENSE)
