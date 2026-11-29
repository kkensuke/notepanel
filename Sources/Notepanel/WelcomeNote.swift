/// The note the first run opens with: the basic formatting, to try out, and the main keys. Keep its
/// keys in step with KeysWindow.swift.
let welcomeNote = #"""
# Welcome to notepanel

Press ⌃⌘N in any app to show or hide this panel. Notes save as you type, as Markdown files named after their first line.

## Try it
- [ ] Click the box to tick this task
- [ ] Select a word and press ⌘B for **bold** or ⌘I for *italic*
- [ ] ⇧⌘X strikes ~~through~~, and ⌘E makes `code`
- [ ] ⌘-click the link: https://github.com/kkensuke/notepanel

Point at the code below for a Copy button:
```sh
brew upgrade notepanel
```

Point at the math, or put the cursor in it, to see it typeset: $e^{i\pi} + 1 = 0$
$$
\int_0^1 x^2 \, dx = \frac{1}{3}
$$

## Keys
- ⌘N new note
- ⌘P switch notes
- ⌘F search all notes
- ⌘Y earlier versions of this note
- ⌘W or Esc hide the panel
- ⌘, settings
- ⇧⌘/ all the keys

Done? ⌘P, then ⌘⌫, moves this note to the Trash.

"""#
