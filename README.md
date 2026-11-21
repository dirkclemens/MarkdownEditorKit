# MarkdownEditorKit

Markdown editor component for macOS apps (SwiftUI + AppKit), shared by
[MarkdownEditor](https://github.com/dirkclemens/MarkdownEditor) and
[xNotes](https://github.com/dirkclemens/xNotes).

- `MarkdownEditor` – SwiftUI view wrapping an `NSTextView` with incremental syntax
  highlighting, optional line numbers, the system find bar (find & replace),
  clickable links and typing aids that are suppressed inside code
- `MarkdownEditorTheme` – 11 built-in color themes (`MarkdownEditorTheme.builtInThemes`)
- `MarkdownHTMLConverter` – Markdown to HTML (CommonMark basics plus tables, task lists,
  footnotes, definition lists, heading IDs, highlight, sub/superscript, emoji shortcodes)

## Usage

```swift
import MarkdownEditorKit

MarkdownEditor(
    text: $text,
    font: .monospacedSystemFont(ofSize: 14, weight: .regular),
    theme: lightTheme,
    options: EditorOptions(showsLineNumbers: true, usesFindBar: true),
    highlight: currentMatch,      // optional: select and reveal a range
    autoFocus: true
)

let html = MarkdownHTMLConverter().convert(markdown)
```

With `usesFindBar`, the app provides the menu commands (Edit › Find) and sends
`performTextFinderAction(_:)` to the text view (see `onTextViewReady`).

## Requirements

macOS 14 or later, Swift 6.2 toolchain (Xcode 26).

## Tests

```bash
swift test
```

## License

MIT – see [LICENSE](LICENSE).
