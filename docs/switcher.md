# notepanel: design of the switcher

English | [日本語](switcher.ja.md)

- Status: implemented. The page's behavior is checked by automated tests in headless Chrome. §9
  lists what to check on a Mac.
- Written: 2026-11-22
- Code: the changes from `32ed19a` in `kkensuke/notepanel`
- Related: §5.1 (Showing and hiding), §5.4 (The switcher), §5.9 (Bridge messages) and §6 (Keys) of
  `docs/design.md`

## 1. Purpose and scope

The switcher, the view for finding and opening notes, comes up in a window of its own, outside the
panel at its left, instead of over the note. Selecting a row in its list shows that row's note in
the panel beside it. Finding in a note is also done in the switcher, and the editor's search panel
is removed.

The design follows four principles:

- Where the focus goes is decided simply for each way of opening the switcher: in the list to switch
  notes, in the search field to search.
- The code changes little.
- No feature is added that can't be used without an explanation.
- Rows share their heights and margins, for a tidy look.

This document covers the switcher from opening it to showing the chosen note and closing it. The
history view, which ⌘Y opens, is out of scope.

## 2. Changes from the previous design

Table 1 lists the main changes from the previous design. §3 defines the terms.

Table 1: Main changes from the previous design

| Item | Previous design | This design |
|---|---|---|
| Where the switcher shows | It covers the whole panel | In a window of its own, outside the panel at its left. The panel and the title bar don't change |
| The selected row's note | Shown in a preview under the list | Shown in the note beside the list. There is no preview and no divider bar |
| Focus | Always in the search field | In the list when opened with ⌘P, and in the search field when opened with ⌘F. Tab goes between the two |
| ⌘F | Opens the editor's search panel | Opens the switcher with the focus in the search field |
| Finding in a note | Done in the editor's search panel, which can also replace | Done in the switcher, which marks the matches in the open note. There is no replace |
| Order while searching | Notes whose name matches come first | The starting note comes first. The rest keep the order of the previous design |
| Row selected on opening | The first row | The open note's row |
| ↩ in the search field | Opens the selected row | Moves the focus to the first row of the list |
| ↑↓ in the search field | Select rows. Only ↑ on the first row goes back in the search history | Go back and forward in the search history |
| Reordering pinned notes | Drag the handle at a row's left | Drag the key label (⌘1 and so on). There is no handle |
| Margins of the list | Margins at the list's left, right and top | None. Rows run from edge to edge of the switcher |

The search itself (splitting the text into search terms, the characters treated as the same, how a
match is decided) and the form of the results, headings over match rows, are unchanged from the
previous design.

## 3. Terms

Table 2 lists the terms this document uses.

Table 2: Terms used in this document

| Term | Meaning |
|---|---|
| Switcher | The view for finding and opening notes. The menu calls it "Search Notes" |
| Search field | The input at the top of the switcher |
| Search term | Each of the strings that whitespace splits the search field's text into |
| Search history | The record of earlier searches |
| List | The rows under the search field |
| Row | One item of the list that ↑↓ can select. There are two kinds: note rows and match rows |
| Note row | A row that stands for one note |
| Match row | A row that stands for one match of a search term in a note's text, shown as the line of the text that the match is on |
| Heading | A note's name, placed over its match rows while searching |
| Selected row | The row that is selected in the list |
| Starting note | The note that was open when the switcher opened |
| Mark | The yellow laid under the places in a note's text that match a search term |
| Switcher's window | The window at the panel's left that shows the switcher |
| Note's page | `web/index.html` as loaded in the panel's web view. It shows the note and the history view |
| Switcher's page | The same `web/index.html`, loaded in the web view of the switcher's window. Swift tells it that it is the switcher's page, and it shows only the switcher |
| Previous design | The implementation before this design: the switcher covers the whole panel, with a preview under the list |

## 4. Specification

### 4.1 Opening and closing

Four actions open the switcher (Table 3). ⌘P and ⌘F toggle it with each press. If the focus isn't
where the key puts it, though, the key moves the focus there instead of closing the switcher.

Table 3: Actions that open the switcher

| Action | While the switcher is closed | While the switcher is open |
|---|---|---|
| ⌘P (in the panel) | Opens it with the focus in the list | Closes it if the focus is in the list. Otherwise moves the focus to the list |
| ⌘F (in the panel) | Opens it with the focus in the search field | Closes it if the focus is in the search field. Otherwise moves the focus to the search field and selects all its text |
| The list button in the title bar | Opens it with the focus in the list | Closes it wherever the focus is |
| "Search Notes" in the menu, and the Search notes hot key | Shows the panel and opens the switcher with the focus in the search field | Doesn't close it: moves the focus to the search field and selects all its text |

Just opened, the switcher has an empty search field and the open note's row selected. Opened with
⌘P, it lets ↑↓ go from note to note at once, because the switcher is used more often to open another
note than to search.

With text selected in the note, ⌘F searches for that text. It works as typing the text in the search
field and pressing ↩ does (§4.6): the text goes into the search field, and the focus moves to the
first row of the list. In the following cases the selection isn't used, and ⌘F works as in Table 3.

- The selection spans more than one line.
- The selection is only whitespace.
- The selection is one that the switcher's search left (§4.6). This lets ⌘F start a new search right
  after one has ended.
- The focus isn't in the note.

The following close the switcher. Closing it returns the focus to the note, and the note in sight
stays open.

- An action of Table 3.
- Esc in the switcher. If the hot key or "Search Notes" in the menu brought up a hidden panel to
  open the switcher, one Esc closes the switcher and hides the panel too.
- Esc in the note, after the focus has moved to the note with the switcher still open.
- ↩ in the list, or a double-click on a row (§4.6).
- Opening a note from outside the switcher (⌘N, ⌘1 to ⌘9).

A message in the footer doesn't close the switcher, because the switcher doesn't cover the footer.

The switcher can be used together with the panel's other features. The switcher is in a window of
its own outside the panel, so none of them overlaps it.

- **The history view (⌘Y).** Opening the switcher doesn't close the history view. ⌘Y with the
  switcher open moves the focus to the panel and opens the history view. Showing another note from
  the list closes the history view, as any other way of opening another note does.
- **⌃Tab and ⌃⇧Tab.** They go to the next and the previous note with the switcher open. The note
  they open is selected in the list too (§4.6).
- **⌃⌘M.** It moves the panel to its default place and size with the switcher open. The switcher
  moves with the panel.

### 4.2 Layout

The switcher comes up in a window of its own, outside the panel at its left. From the top, it has
the search field and the list. Figure 1 shows it during a search.

```
                       ┌───────────────────────────────────┐
                       │ o o [=]    Weekly plan    [+] [/] │  title bar
┌──────────────────────┼───────────────────────────────────┤
│ Q api        6 notes │ # Weekly plan                     │
├──────────────────────┤                                   │
│ Weekly plan          │ - [x] Send the final slides       │
│ │ Review the API d...│ - [ ] Review the API design notes │
│ API design notes     │                                   │
│ │ One API for the ...│ ## Ideas                          │
│ │ Keep the API sma...│                   213 characters  │
└──────────────────────┴───────────────────────────────────┘
```

Figure 1: The switcher during a search. At the left is the switcher's window (the search field and
the list), and at the right the panel (the title bar and the note). `[=]` at the left end of the
title bar is the list button

The switcher's window is shown as follows.

- It sits flush against the panel's left edge, with its top at the bottom of the title bar. It is at
  most tall enough to show exactly ten note rows under the search field, and where the panel is
  shorter it ends at the panel's bottom. The panel and the title bar keep their place and size. So
  the list button is at the same place whether the switcher is open or closed, and clicking that
  place opens and closes it.
- It is a child window of the panel. It moves with the panel, and its height follows when the panel
  changes size. It hides with the panel and comes back with it.
- Also while the switcher has the focus, window managers such as Rectangle are made to move the
  panel, not the switcher's window (`docs/design.md` §5.2).
- Its background is the same glass and scrim as the panel's, and follows the background opacity set
  in Settings.
- Its corners are rounded by 7 px: a row's corner radius (6 px) plus the 1 px edge. This way the
  selected row's frame isn't cut off at a bottom corner.
- It has no shadow, because once the switcher's window becomes the key window, the shadow follows
  the window's square frame instead of its round corners.
- Its width is 220 pt by default and at least 140 pt. Dragging the switcher's left edge changes it,
  no further than the display's left edge. The width is saved when the switcher closes.
- Where the distance to the display's left edge is less than the switcher's width, the panel moves
  right by the difference while the switcher is open. When the switcher closes, the panel moves back
  if it is still where it was put.

The switcher itself is built as follows.

- The search field has no border around its input, a magnifying glass icon at its left, and the
  count at its right end. A thin rule separates the search field from the list.
- The list is under the search field and runs to the bottom of the switcher. When the rows don't
  fit, only the list scrolls.
- Rows run from the switcher's left edge to its right edge. The list has no margin at its left,
  right, top or bottom.
- While the list has the focus, the selected row has a frame in the accent color (1.5 px thick),
  which shows where the focus is.
- A thin line runs around the switcher's edge.

Table 4 gives the dimensions. The values in px are for the default interface text size of 15 px.

Table 4: Dimensions (for an interface text size of 15 px)

| Part | Size | How it is set |
|---|---|---|
| Width of the switcher | 220 pt | The default. Dragging the switcher's left edge changes it. At least 140 pt |
| Corner radius of the switcher | 7 px | A row's corner radius plus the 1 px edge |
| Height of the switcher | At most the search field + 300 px + 2 px | Ten note rows, and the edge above and below. The panel's height where the panel is shorter |
| Height of a note row (with the search field empty) | 30 px | Twice the interface text size |
| Height of a heading and of a match row | 26 px | Twice the interface text size, less 4 px |
| Text size of a match row | About 13 px | 0.87 times the interface text size |
| Text size of the count | 12 px | 0.8 times the interface text size |
| Padding at a row's left and right | 8 px | Fixed. It lines up the search field's icon with the left of the note names |
| Corner radius of a row | 6 px | Fixed |

Row heights are whole numbers of px. With a fraction, the rows would shift slightly as ↑↓ move the
selection.

### 4.3 The list with the search field empty

With the search field empty, the list has every note as a note row.

- Pinned notes come first, in the order the user gave them, then the other notes, most recently
  changed first.
- A note row has, from the left, the note's name, the key label (⌘ and a number), the pin button and
  the trash button. The two buttons always show, wherever the pointer is.
- The first to ninth pinned notes have a key label. Dragging the key label reorders the pinned
  notes. There is no handle just for reordering, so that its width goes to the note's name.
- At most 200 note rows are listed.
- The right end of the search field shows the number of notes in the list, as "12 notes".

### 4.4 Search

A search splits the search field's text into search terms and finds the notes that have every term.
Each time the text changes, the results are made again and the first row of the list is selected. If
the open note is among the results, the matches in its text are marked (§4.6).

The search field's text is split at whitespace, and each piece is a search term. The full-width
space that a Japanese input method types splits it too. In search terms, note names and text alike,
the following are treated as the same.

- Upper and lower case
- Full-width and half-width letters, digits and signs ("ＡＰＩ" and "api")
- Full-width and half-width spaces

This never turns one character into two, so a position found is the same position in the original
text.

Names and text are matched differently.

- A note's name is matched fuzzily. If the name contains the search term as a run, that run is the
  match. Of several runs, one at the start of a word is preferred. Without a run, the name still
  matches if it contains the term's characters in order.
- Text is matched by substring. Every place that contains the search term as it is is a match.

A note is a result when every search term matches in its name or in its text. Each term may match in
a different place. For example, "meeting budget" matches a note with "meeting" in its name and
"budget" in its text. Every term is required so that adding terms narrows the results. Obsidian's
search also returns the files that contain every word separated by spaces (see Sources).

Among the results, the starting note comes first, so that when finding in one note, that note's
match rows are at the top of the list. Of the remaining notes, those matched by name come first.
Table 5 gives the rules. Notes that the rules don't order keep the order they have with the search
field empty (§4.3).

Table 5: Order of the results

| Rank | Condition | Order within the same condition |
|---|---|---|
| 1 | It is the starting note | There is only one |
| 2 | Every search term matches in its name | Higher total score of the matches in the name first |
| 3 | Neither rank 1 nor rank 2 | More search terms that the name contains as a run first |

When ⌘F is pressed with text selected in the note (§4.1), the note open at that moment becomes the
starting note.

The score of a match in a name adds the following points for each character of the search term, and
subtracts 0.01 times the number of characters in the name. The length is subtracted so that, for the
same match, a shorter name comes first.

- 5 points for a character matched right after the one before it
- 3 points for a character matched at the start of a word: at the start of the name, or right after
  a space, `-`, `_`, `.` or `/`
- 1 point for any other character

There are limits on how much the list shows. At most 200 notes are results. Once the list reaches
500 rows, the notes after that one aren't listed, and don't show until more search terms narrow the
results. While searching, the count at the right end of the search field is the number of notes
found.

### 4.5 How results are shown

While searching, the list has, for each note found, a heading and its match rows under it. This is
the form of VS Code's search results (Figure 1).

- A heading shows the note's whole name. Only when the name doesn't fit the width is it cut short at
  the end.
- There is one match row for each match in the text. A line of the text with several matches has as
  many match rows (as in VS Code), so that ↑↓ go through the matches on one line one by one.
- A match inside another match gets no match row, though. Otherwise, when one search term contains
  another (such as the `o` of `foo o`) or the same term is typed twice, rows with the same text
  would be listed over and over.
- All of a note's match rows are listed from the start, with no limit per note.
- ↑↓ select match rows, and skip the heading of a note that has match rows.

For a note with no match rows, the heading itself can be selected, as a note row. A note has no
match rows when it matched by name alone, with no search term in its text, or when the only matches
in its text are in a first line that says the same as its name.

When the first line of the text is the same string as the note's name, the first line gets no match
row. A note is named after its first line, and this keeps a row that says the same as the heading
from following it. The two are compared without the markers at the start of the line, such as a
heading's `#`.

A match row shows its line of the text on one line. Its text is made in these steps.

1. The line's indentation, its list and quote markers, a heading's `#` and the `|` a table row
   starts with are left out.
2. If the row's match ends past width 48, the text starts partway into the line, with "…" in front.
   It starts right after the first whitespace between 8 characters before the match and the match.
   If there is none, it starts 8 characters before the match.
3. The text is at most 120 characters long. What doesn't fit the list's width is cut off at the end.

The width in step 2 counts a half-width character as 1 and a full-width character, such as a
Japanese one, as 2.

Matched characters are in the text color with a yellow underline 2 px thick. They aren't in bold.
The yellow is the same as the darker of the two marks in the note.

- In a match row, only that row's match is underlined. This tells the match rows of one line apart
  by their match.
- In a heading, the search terms that the name contains as a run are underlined.
- A fuzzy match of scattered characters is underlined only in the heading of a note whose name
  matched every search term. This keeps characters that happen to be in order from being underlined
  in the name of a note that matched in its text.

The look is set as follows.

- A heading has the same left position and text size as a note's name has with the search field
  empty.
- A match row has a vertical rule at its left, and smaller text in a fainter color than a heading
  (Table 4).
- While searching, the key labels, the pin buttons and the trash buttons don't show. ⌘⌫ still moves
  a note to the Trash while searching.
- When selecting a match row scrolls the list, one row's height stays clear above the match row, so
  that the note's heading is in sight when moving up.
- With no results, the list says "No notes match".

### 4.6 Selecting rows and showing notes

The search field and the list each take the focus. ↑↓ don't go from one to the other, because ↑↓ in
the search field are for the search history (§4.7). Tab, ⌘P and ⌘F go between the two.

While the list has the focus, the selected row's note shows beside the switcher.

- ↑↓ select the row before or after, and show its note.
- A click on a row moves the focus to the list, selects the row and shows its note. A click on a
  heading is the same as a click on that note's first match row.
- ↩ closes the switcher with the selected row's note left open. So does a double-click on a row.

↩ in the search field moves the focus to the first row of the list and shows that row's note. ↑↓
then go through the match rows in order. If the starting note is among the results, the first row is
the starting note's first match row (§4.4).

Showing a note really opens it. The note's name in the title bar changes to that note's too. So
closing the switcher with Esc doesn't go back to the starting note. There is no separate display for
a preview, so that the editor needs no code that puts the open note's state aside and brings it
back.

Table 6 shows the state of the note after it is shown, for each kind of row.

Table 6: Kinds of rows, and the state of the note once it is shown

| Kind of row | Selection and cursor | Scroll position | Marks |
|---|---|---|---|
| Match row | The row's match is selected | The match is in the middle of the view | On every match in the text |
| Note row (with a match in the first line of the text) | The first match in the first line is selected | The match is in the middle of the view | On every match in the text |
| Note row (with no match in the text, including when the search field is empty) | The cursor stays where it last was | Stays where it last was | None |

Marks work as follows.

- There are two kinds of mark: a dark yellow under the match selected in the list, and a pale yellow
  under the other matches.
- While text is typed in the search field, the matches in the open note get pale yellow marks, made
  again each time the text changes. This is how the switcher also serves to find in one note.
- The note's page makes the marks by searching the open note's text as it is now for the search
  terms. Even if the note has changed since the list was made, the marks are on the matches in the
  text as it is now.
- The marks go when the note is edited, when another note is shown, and when the switcher closes.

The selection of a match stays after the switcher closes, so typing then replaces the match. This
selection isn't used as the search text the next time ⌘F is pressed (§4.1).

If the note has changed since the list was made and the text at the remembered position is no longer
the search term, the first match in the note is selected.

Showing a note goes in the following order. The switcher's page and the note's page talk through
Swift.

1. The user selects a row. The switcher's page sends `select` to Swift, with the note's name and
   where to land (`land`: the search field's text and the position of the row's match).
2. Swift opens the note and sends `open` to the note's page, with the `land` it received as it is.
3. The note's page shows the note and sets the selection, the scroll position and the marks by
   `land`.

Each time the search field's text changes, the switcher's page sends the text to Swift with `marks`.
Swift passes it to the note's page, which makes the marks again.

When a note opens from outside the list with the switcher open (by ⌃Tab, or when the open note is
moved to the Trash), Swift tells the switcher's page which note it is with `current`. The switcher's
page selects that note's first row and, while searching, has the note marked. This keeps the list's
selection and the note in sight from disagreeing.

### 4.7 Search history

↑↓ in the search field go through earlier searches. These are the keys VS Code's search field uses.

- A search that was used is added to the search history. Used means that a row of its results was
  selected and its note shown. If the search field isn't empty when the switcher closes, its text is
  added too.
- If the same text is already in the search history, the older one is removed. The search history
  holds at most 50 searches, and is gone when the app quits.
- ↑ in the search field puts the search before in the search field, selects all of it, and searches
  for it. Pressing ↑ again goes further back.
- ↓ comes forward again. In the end it comes back to the text the search field had before going
  back.
- A search that is the same as the search field's text is skipped. At the oldest search, ↑ goes no
  further.
- Typing a character makes going back start over from the latest search.

← and → aren't used for this. They move the cursor in the search field, and taking them would keep a
recalled search from being edited before it is used.

### 4.8 Keys and mouse

Table 7 lists the switcher's keys. What ↑↓, ↩ and Tab do depends on whether the focus is in the
search field or in the list.

Table 7: Keys in the switcher

| Key | With the focus in the search field | With the focus in the list |
|---|---|---|
| ↑ / ↓ | Go back / forward in the search history (§4.7) | Select the row before / after and show its note (§4.6) |
| ↩ | Moves the focus to the first row of the list and shows that row's note | Closes the switcher with the selected row's note left open |
| Tab | Moves the focus to the list | Moves the focus to the search field |
| Esc | Closes the switcher. A panel that the hot key brought up is hidden at the same time (§4.1) | The same as in the search field |
| ⌘⌫ | Moves the selected row's note to the Trash, after asking | The same as in the search field |
| ⌥↑ / ⌥↓ | Move a pinned note up / down. Only with the search field empty | The same as in the search field |
| ⌘A | Selects all the text in the search field | Not assigned |

Besides these, ⌘P and ⌘F move the focus or close the switcher (§4.1). ⌘1 to ⌘9 open the first to
ninth pinned note and close the switcher.

Table 8 lists what the mouse does.

Table 8: Mouse actions in the switcher

| Action | What it does |
|---|---|
| Click on a row | Moves the focus to the list, selects the row and shows its note |
| Click on a heading | The same as a click on that note's first match row |
| Double-click on a row or a heading | Closes the switcher with the clicked row's note left open |
| Drag on a key label | Reorders the pinned notes. Only with the search field empty |
| Click on a pin button | Pins or unpins the note |
| Click on a trash button | Moves that row's note to the Trash, after asking |
| Drag on the switcher's left edge | Changes the switcher's width (§4.2) |

While a Japanese input method is composing, Enter, Esc and the arrow keys don't act on the switcher.

When the confirmation before moving a note to the Trash closes, the focus goes back to where it was
in the switcher: the list or the search field. When typing a note's name in the title bar ends, the
focus goes to the note.

## 5. Bridge messages

The note's page and the switcher's page each have an `EditorBridge` of their own. The two pages
don't talk to each other directly; Swift passes their messages on. Table 9 lists the messages that
concern the switcher. The Page column is the page that Swift talks to. Compared with the previous
design, `switcher` has new contents; `switcherShown`, `marks`, `close`, `current`, `side` and
`sideWidth` are added; and `noteShare` is removed, both the one in `options` and the message.

Table 9: Messages that concern the switcher

| Direction | Name | Page | Contents |
|---|---|---|---|
| Swift→JS | `side` | Switcher | Makes this page the switcher's page. Sent each time the page loads |
| Swift→JS | `switcher` | Switcher | `{notes, current, key, find, force, toggle, dismiss, picked}`: opens or closes the switcher. `current` is the open note's name. `key` is whether the switcher's window has the focus. With `find` true the focus goes to the search field, and with it false to the list. With `toggle` true the switcher closes wherever the focus is. With `force` true it doesn't close. With `dismiss` true, Esc hides the panel too. `picked` is text to search for at once (§4.1) |
| JS→Swift | `switcherShown` | Switcher | `{shown, height}`: whether the switcher has opened or taken the focus (true), or closed (false). `height` is the limit on the window's height, sent when the switcher opens or takes the focus (§4.2) |
| Swift→JS | `close` | Switcher | Closes the switcher |
| Swift→JS | `current` | Switcher | A note's name: the note that was opened from outside the list. Its first row is selected (§4.6) |
| JS→Swift | `select` | Switcher | `{id, land}`: opens a note. `land` is `{query, place}`: the search field's text and the position of the row's match (null for a row with no match) |
| Swift→JS | `open` | Note | `{id, text, opening, land}`: opens a note. `land` is what `select` brought, as it is, and is absent unless the note is opened from the switcher. `keep` is removed |
| JS→Swift | `marks` | Switcher | `{query}`: the search field's text. Sent each time the list is made again |
| Swift→JS | `marks` | Note | The search field's text: the page finds it in the open note and makes the marks again. When the switcher closes, an empty string clears the marks |
| JS→Swift | `sideWidth` | Switcher | `{width}`: the switcher's width, worked out from the drag on its left edge |
| JS→Swift | `escape` | Note | Esc, when nothing else handled it. Closes the switcher if it is open, and otherwise hides the panel |
| JS→Swift | `escape` | Switcher | Hides the panel (with `dismiss`) |
| Swift→JS | `renamed` | Both | `{from, to}`: a note has a new name. The switcher's page renames the note in the list, and the starting note |
| Swift→JS | `notes` | Switcher | Updates the list |
| Swift→JS | `focus` | Both | Takes the focus. The switcher's page puts it back where it was: the list or the search field |
| Swift→JS | `status` | Note | Shows a message in the footer. The switcher doesn't close |
| JS→Swift | `trash`, `pin`, `orderPins` | Switcher | Move a note to the Trash, pin or unpin a note, save the order of the pinned notes |

Besides these, on ⌘F Swift calls `findText()` in the note's page (`evaluateJavaScript`).
`findText()` returns the selected text if it meets the conditions of §4.1, and an empty string
otherwise.

Table 10 gives the values that `switcher` carries for each action of Table 3. The switcher's page,
which knows where the focus is, decides whether to open or close and where the focus goes.

Table 10: Actions that open the switcher, and the values in `switcher`

| Action | Swift function | `find` | `force` | `toggle` | `dismiss` | `picked` |
|---|---|---|---|---|---|---|
| ⌘P | `toggleSwitcher` | false | false | false | false | empty |
| ⌘F | `find` | true | false | false | false | The value of `findText()`, if the panel has the focus |
| The list button in the title bar | `browseClicked` | false | false | true | false | empty |
| "Search Notes" in the menu, and the Search notes hot key | `search` | true | true | false | true if the panel was hidden | empty |

On `switcherShown`, Swift brings the switcher's window up or takes it away with `setSwitcherShown`
(§4.2). When the switcher has closed, Swift sends an empty `marks` to the note's page to clear the
marks, and gives the note the focus.

## 6. Implementation

### 6.1 Files changed

This section names the files and functions as they were when this design was implemented.
`PanelController.swift` and `main.js` have since been split into several files. Table 2 of
`docs/design.md` has the files as they are now.

Table 11 lists the files changed and what each does. Besides these, `web/editor.js`, the bundle
built from `editor/src`, is built again.

Table 11: Files changed and what they do

| File | Role | Main functions and elements |
|---|---|---|
| `editor/src/logic.js` | The search. Unchanged from the previous design | `fold`, `searchTerms`, `fuzzyMatch`, `rankNotes`, `snippetAt` |
| `editor/src/main.js` | What the switcher's page shows and does. In the note's page, the marks, and going to a row's match | Switcher: `showSwitcher`, `closeSwitcher`, `update`, `show`, `recall`, `onKey`. Note: `land`, `markMatches`, `findText` |
| `web/index.html` | The switcher's elements. The preview and the divider bar are removed, and the list can take the focus. The left edge that changes the width (`#edge`) is added | `#results`, `#edge` |
| `web/style.css` | The look of the switcher's page | `.side`, `#switcher`, `#edge`, `#results`, `.key` |
| `Sources/Notepanel/PanelController.swift` | The switcher's window, passing messages between the two pages, ⌘F, and the list button in the title bar | `configureSide`, `setSwitcherShown`, `placeSide`, `handleSwitcher`, `find`, `showSwitcher`, `browseClicked` |
| `Sources/Notepanel/App.swift`, `Settings.swift` | The `noteShare` setting is removed, and the defaults for the switcher's width are added | `Prefs.defaultSideWidth`, `Prefs.minSideWidth` |
| `Sources/Notepanel/KeysWindow.swift` | The list of keys is brought in line with Table 7 | `switcherKeys`, `editingKeys` |

`main.js` keeps the list's rows in `rows`. A row is a note and `at`, the number of the match to
show. A row with no match has an `at` of −1. `shown` is the row whose note was last shown. Making
the list again clears `shown`.

### 6.2 Approach

Table 12 shows where each feature lives.

Table 12: Where each feature lives

| Feature | Where it lives | Effect on existing code |
|---|---|---|
| The switcher's window | A borderless `NotePanel`, shown as the panel's child window. The same page is loaded in another web view and made the switcher's page with `side` | The layout of the panel, the title bar and the note's page doesn't change. The window gets the same key commands and shortcuts as the panel |
| Showing a note | The round trip of `select` → `open` from the previous design, with where to land (`land`) added. Swift only passes it on, without reading it | Swift's opening of a note is unchanged, apart from passing `land`. The CodeMirror for the preview is removed |
| Selection, scroll position, marks | The note's page sets them in one place (`land`), right after it receives `open` | None |
| Marks in the note | A state of its own in the editor (`marks`) holds the positions of the matches that the note's page found in the text as it is now | CodeMirror's search isn't used. The search panel and its key bindings are removed |
| Opening, closing and focus | Decided in one place, `showSwitcher` in the switcher's page. Swift only passes which action it was, with `find`, `force` and `toggle`, and whether the switcher's window has the focus, with `key` | No separate message for each action |
| ⌘F searching for the selected text | Swift calls `findText()` in the note's page and passes the result to the switcher's page as `picked` | None |
| Keys | The search field and the list have the same function (`onKey`). Only what depends on where the focus is branches inside it | None |
| Search history | Recorded in the function that selects a row and shows its note (`show`) and in the one that closes the switcher (`closeSwitcher`) | The code for each way of closing isn't touched |
| Esc | For Esc in the note, Swift decides whether to close the switcher or hide the panel. Whether Esc in the switcher hides the panel is decided by Swift's `search()` and passed with `dismiss`, as in the previous design | None |

`selectNextOccurrence` (⌘D) and `selectSelectionMatches` (⇧⌘L) were among the key bindings of
CodeMirror's search. Only these two are bound again, so that they still work without the search
panel.

### 6.3 Deliberate simplifications

The following five are kept simple to keep the code small. The code marks them with `// shortcut:`
comments.

- Each keystroke converts the text of every note so that the characters of §4.4 compare as the same
  (`fold`). This takes about 8 ms for 500 notes of 4 kB each. If typing starts to lag, keep the
  converted texts.
- The list stops at the note that takes it to 500 rows (§4.4).
- The search history is kept in JS and is gone when the app quits (§4.7). To keep it, send it to
  Swift and save it there.
- The room up to the display's left edge is checked only as the switcher opens. If the panel is
  moved to the left edge while the switcher is open, by hand, by ⌃⌘M or by a window manager, the
  switcher ends up off the display.
- Pinned notes from the tenth on have no key label, so they can't be reordered by dragging. ⌥↑ and
  ⌥↓ can reorder them.

## 7. Tests

- `npm test`: tests the characters treated as the same, splitting into search terms, matching in
  names, the order, requiring every search term, the handling of the first line, and the text of
  match rows.
- `npm run smoke`: runs the note's page and the switcher's page in headless Chrome, each in a window
  of its own. The test stands in for Swift in passing messages on, and checks what each page sends
  and what it does with the messages it receives. In the switcher's page: that it hides the editor
  and fills the window; the focus and the selected row when opened with ⌘P and with ⌘F; toggling
  (`find`, `force`, `toggle`, `key`); the order of headings and match rows; the starting note's
  place; the `land` of `select`, and `marks`; ↩ in the search field and ↑↓ in the list; Tab; clicks
  on rows and headings; searching with `picked`; the search history; where the focus goes back to;
  `dismiss` and `escape`; `close`; `current`; dragging a key label; `sideWidth` from dragging the
  left edge; and the limit on the window's height. In the note's page: the selection and the marks
  from `land`; the marks in text that has changed; `marks`, including that it doesn't close the
  history view and that an empty string clears the marks; and `findText()`.
- CI: `NotepanelChecks` and the universal build, `npm test` and `npm run smoke`. It also checks that
  `web/editor.js` is what building `editor/src` again makes.

## 8. Alternatives not taken

Table 13 lists the alternatives that were considered and not taken, with the reasons.

Table 13: Alternatives not taken, and why

| Area | Alternative | Why it wasn't taken |
|---|---|---|
| Layout | Cover the whole panel, with a preview under the list (the previous design) | The whole note can't be seen while a row stays selected. ↑↓ in the search field select rows, so ↓ can't be used for the search history |
| Layout | Put the switcher at the note's left, within the panel's width | The note gets narrower, and its line wrapping changes each time the switcher opens |
| Layout | While the switcher is open, widen the panel to the left by the switcher's width and put the switcher in that part (the prototype just before this design) | The title bar stretches with the panel, so the list button moves left on opening. Clicking the same place again doesn't close the switcher |
| Layout | Give the switcher's window a shadow | Once it is the key window, the shadow follows the square frame instead of the round corners, and the corners look pointed |
| Layout | Only while the switcher is open, move the note's web view into another window that covers both the switcher and the note | The page needn't be split in two, but the confirmation before moving a note to the Trash (a sheet on the panel) is hidden under that window. Moving the web view between windows on every opening and closing may also make the note vanish for a moment |
| Layout | Margins at the list's left, right, top and bottom | Unused space is left outside the selected row's frame |
| Layout | A handle just for reordering at a row's left (the previous design) | Less width is left for the note's name. Grabbing the key label is enough |
| Focus | Go between the search field and the list with ↑↓ | ↑↓ in the search field can no longer be used for the search history. Putting the focus in the list with ⌘P and in the search field with ⌘F is enough |
| Focus | Keep the focus in the search field, and step through the matches with ↩ and ⇧↩ | It is another way of doing what ↑↓ in the list do. With ↩ moving the focus to the list, one way is enough |
| Search | Keep the editor's search panel (replace, ⌘G) | There would be two searches. A tool for writing short notes doesn't need replace |
| Search | When ⌘F is pressed with text selected, select the match at the selection | It would work differently from typing the text and pressing ↩ |
| Search | Find the notes that contain any of the search terms | Adding terms adds results, so they can't narrow them (§4.4) |
| Search history | Go through the search history with ← → | They already move the cursor in the search field (§4.7) |
| Showing results | Put the matched text in bold | The underline is enough |
| Showing results | The note's name in a left column, and the text of its match rows in a right column | From a note's second row on, the left column is blank. A fixed column width is often too wide, and a narrow one cuts the names short |
| Showing results | Keep the note's heading fixed at the top of the list while scrolling | The heading overlaps the text of the rows under it and looks bad. It was replaced by keeping one row's height clear above a match row (§4.5) |
| Showing a note | Show the selected row's note for the moment, without opening it | The editor would need code that puts the open note's state aside and brings it back, and a failure to bring it back would leave the note uneditable (§4.6) |

## 9. Known limits and what to check on a Mac

The known limits are the following.

- There is no replace in a note, and no ⌘G to go to the next match.
- There are two web views, and keeping two pages loaded takes that much more memory.
- While the switcher's window has the focus, the panel isn't the key window.

The page's behavior is checked by automated tests in headless Chrome, whose fonts and text rendering
differ from those of WKWebView, which the app uses. The Swift side that handles the switcher's
window (`SwitcherWindow`, `PanelController`) has no automated test other than the CI build. So the
following are checked on a Mac.

- Opening and closing the switcher doesn't change the place or size of the panel, the title bar or
  the note. Two clicks on the list button at the same place open the switcher and close it.
- The switcher's window sits flush against the panel's left edge, with its top at the bottom of the
  title bar. Its height stops where exactly ten note rows show, and where the panel is shorter its
  bottom is at the panel's bottom.
- With or without the focus, the switcher's corners are round by 7 px, and the selected row's frame
  isn't cut off at a bottom corner.
- How the panel's traffic lights and shadow look while the switcher's window has the focus.
- A click moves the focus between the switcher and the note, and keys reach the one with the focus.
  The first click also selects the row, or places the cursor in the note.
- Dragging the switcher's left edge changes its width, and the next time it opens it has the same
  width. Moving or resizing the panel takes the switcher along.
- Opened near the display's left edge, the switcher moves the panel right, and closing it moves the
  panel back.
- Hiding the panel (⌘W, the hot key) and showing it again takes the switcher away with it and brings
  it back.
- Right after opening, neither the list from the last time nor an empty window shows for a moment.
- ⌘F works from anywhere: the note, the search field, the list, and while typing the note's name in
  the title bar. With text selected in the note, ⌘F searches for it.
- After the confirmation before moving a note to the Trash closes, the focus is back in the list and
  ↑↓ go from note to note. When the open note is moved to the Trash, the row of the note opened in
  its place is selected.
- With the switcher open, ⌘Y opens the history view, and ↑↓ and Esc act on the history view. The
  switcher doesn't close.
- With the switcher open, going to another note with ⌃Tab selects that note in the list too.
- With the switcher open, ⌃⌘M moves the panel and the switcher goes with it.
- The underline of a match shows whole, in rows of Latin letters only and in rows of Japanese.
- While a Japanese input method is composing, Enter, Esc and the arrow keys don't act on the
  switcher.
- After the search hot key brings up a hidden panel, Esc closes both the switcher and the panel.

## Sources

- [Search – Obsidian Help](https://obsidian.md/help/plugins/search)
