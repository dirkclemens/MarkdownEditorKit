//
//  MarkdownEditor.swift
//  MarkdownEditorKit
//
//  Created by Dirk Clemens on 20.10.25.
//
//  Markdown-Editor auf Basis von NSTextView mit Syntaxhervorhebung, optionalen
//  Zeilennummern und Suchleiste.
//

import SwiftUI
import AppKit

public struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont
    let theme: MarkdownEditorTheme
    var options: EditorOptions
    let gutterWidth: CGFloat
    let separatorWidth: CGFloat
    /// Bereich, der ausgewählt und sichtbar gemacht wird (z. B. der aktuelle Suchtreffer).
    var highlight: MarkdownEditorHighlight?
    /// Macht die Text View zum First Responder, wenn sie erscheint und wenn der Wert `true` wird.
    var autoFocus: Bool
    var onTextViewReady: ((NSTextView) -> Void)?

    public init(text: Binding<String>,
                font: NSFont = .monospacedSystemFont(ofSize: 14, weight: .regular),
                theme: MarkdownEditorTheme,
                options: EditorOptions = EditorOptions(),
                gutterWidth: CGFloat = 44,
                separatorWidth: CGFloat = 1.0,
                highlight: MarkdownEditorHighlight? = nil,
                autoFocus: Bool = false,
                onTextViewReady: ((NSTextView) -> Void)? = nil) {
        self._text = text
        self.font = font
        self.theme = theme
        self.options = options
        self.gutterWidth = gutterWidth
        self.separatorWidth = separatorWidth
        self.highlight = highlight
        self.autoFocus = autoFocus
        self.onTextViewReady = onTextViewReady
    }

    public func makeNSView(context: Context) -> NSView {
        let coordinator = context.coordinator
        let containerView = NSView()
        containerView.clipsToBounds = true

        let lineNumberView = LineNumberView(separatorWidth: separatorWidth)
        lineNumberView.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.borderType = .noBorder
        scrollView.autohidesScrollers = true

        textView.isRichText = false
        textView.allowsUndo = true
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.textContainer?.lineFragmentPadding = 0

        containerView.addSubview(lineNumberView)
        containerView.addSubview(scrollView)

        let gutterConstraint = lineNumberView.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            lineNumberView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            lineNumberView.topAnchor.constraint(equalTo: containerView.topAnchor),
            lineNumberView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            gutterConstraint,

            scrollView.leadingAnchor.constraint(equalTo: lineNumberView.trailingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: containerView.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])

        coordinator.textView = textView
        coordinator.lineNumberView = lineNumberView
        coordinator.scrollView = scrollView
        coordinator.gutterConstraint = gutterConstraint
        lineNumberView.textView = textView
        lineNumberView.scrollView = scrollView

        textView.delegate = coordinator
        textView.textStorage?.delegate = coordinator

        textView.string = text
        coordinator.applyStyle(to: textView)
        coordinator.applyOptions(to: textView)
        coordinator.highlightNow()

        // Zeilennummern bei jeder Scroll-Bewegung neu zeichnen (Maus, Tastatur, programmatisch)
        // und wenn die Suchleiste den sichtbaren Bereich verschiebt.
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true
        coordinator.observers = [NSView.boundsDidChangeNotification, NSView.frameDidChangeNotification].map { name in
            NotificationCenter.default.addObserver(
                forName: name,
                object: scrollView.contentView,
                queue: .main
            ) { [weak lineNumberView] _ in
                MainActor.assumeIsolated {
                    lineNumberView?.needsDisplay = true
                }
            }
        }

        coordinator.appliedAutoFocus = autoFocus
        if autoFocus {
            coordinator.focusTextView()
        }

        onTextViewReady?(textView)
        return containerView
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let textView = coordinator.textView else { return }

        // Nur Änderungen von außen übernehmen (Öffnen, Zurücksetzen). Ein Vergleich mit
        // textView.string wäre falsch: Während einer Tottasten-Eingabe (` ^ ´ auf deutscher
        // Tastatur) enthält die Text View vorläufigen Text, der noch nicht im Binding steht.
        var needsHighlight = false
        if text != coordinator.syncedText {
            coordinator.syncedText = text
            if textView.string != text {
                let selection = textView.selectedRange()
                textView.unmarkText()
                textView.string = text
                let length = (text as NSString).length
                textView.setSelectedRange(NSRange(location: min(selection.location, length), length: 0))
                needsHighlight = true
            }
        }
        if coordinator.appliedTheme != theme || coordinator.appliedFont != font {
            coordinator.applyStyle(to: textView)
            needsHighlight = true
        }
        if coordinator.appliedOptions != options {
            if coordinator.appliedOptions?.linksAreClickable != options.linksAreClickable {
                needsHighlight = true
            }
            coordinator.applyOptions(to: textView)
        }
        if needsHighlight {
            coordinator.highlightNow()
            coordinator.lineNumberView?.needsDisplay = true
        }

        if let highlight, highlight != coordinator.appliedHighlight {
            coordinator.appliedHighlight = highlight
            coordinator.reveal(highlight.range)
        }

        // Fokus nur beim Wechsel auf `true` übernehmen, sonst würde er anderen Feldern
        // (z. B. einem Suchfeld) bei jedem Update entzogen.
        if autoFocus && !coordinator.appliedAutoFocus {
            coordinator.focusTextView()
        }
        coordinator.appliedAutoFocus = autoFocus
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {
        var parent: MarkdownEditor
        var textView: NSTextView?
        var lineNumberView: LineNumberView?
        var scrollView: NSScrollView?
        var gutterConstraint: NSLayoutConstraint?
        nonisolated(unsafe) var observers: [NSObjectProtocol] = []
        private var pendingHighlight: DispatchWorkItem?
        var appliedTheme: MarkdownEditorTheme?
        var appliedFont: NSFont?
        var appliedOptions: EditorOptions?
        var appliedHighlight: MarkdownEditorHighlight?
        var appliedAutoFocus = false
        /// Tokens des letzten Highlight-Durchlaufs (Grundlage für das inkrementelle Einfärben).
        private var lastTokens: [MarkdownToken]?
        /// Seit dem letzten Durchlauf geänderter Bereich (heutige Koordinaten) und Längenänderung.
        private var pendingEdit: (range: NSRange, delta: Int)?
        /// Text, der zuletzt zwischen Text View und Binding ausgetauscht wurde.
        var syncedText: String

        init(_ parent: MarkdownEditor) {
            self.parent = parent
            self.syncedText = parent.text
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }

        public func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            syncedText = textView.string
            parent.text = syncedText
            lineNumberView?.needsDisplay = true
        }

        public func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                                range editedRange: NSRange, changeInLength delta: Int) {
            guard editedMask.contains(.editedCharacters) else { return }
            recordEdit(editedRange, delta: delta)
            scheduleHighlight()
        }

        /// Verhindert Gedankenstriche überall und typografische Ersetzungen (Anführungszeichen,
        /// Textersetzungen, Autokorrektur) in Code-Blöcken und Inline-Code.
        public func textView(_ textView: NSTextView, didCheckTextIn range: NSRange, types checkingTypes: NSTextCheckingTypes,
                             options: [NSSpellChecker.OptionKey: Any], results: [NSTextCheckingResult],
                             orthography: NSOrthography, wordCount: Int) -> [NSTextCheckingResult] {
            // Bindestrich-Folgen sind in Markdown Syntax (---, | --- |, Setext, Front Matter, Listen),
            // deshalb werden Gedankenstriche nirgends ersetzt – auch nicht im Fließtext.
            let results = results.filter { !$0.resultType.contains(.dash) }

            let substitutions: NSTextCheckingResult.CheckingType = [.quote, .replacement, .correction]
            func isSubstitution(_ result: NSTextCheckingResult) -> Bool {
                !result.resultType.intersection(substitutions).isEmpty
            }
            guard results.contains(where: isSubstitution) else { return results }

            // lastTokens kennt den gerade getippten Text noch nicht (Highlight folgt erst nach 20 ms).
            // Die Attribute dürfen hier nicht geändert werden, sonst verwirft die Text View
            // auch die erlaubten Ersetzungen – deshalb nur tokenisieren, nicht einfärben.
            let tokens: [MarkdownToken]
            if pendingEdit == nil, let lastTokens {
                tokens = lastTokens
            } else {
                tokens = MarkdownTokenizer.tokenize(textView.string)
            }
            let text = textView.string as NSString
            // Die Ranges der Ergebnisse sind relativ zum geprüften Bereich, nicht zum Dokument.
            return results.filter { result in
                !isSubstitution(result)
                    || !MarkdownTokenizer.isCode(at: range.location + result.range.location, in: text, tokens: tokens)
            }
        }

        private var highlighter: MarkdownHighlighter {
            MarkdownHighlighter(theme: parent.theme, font: parent.font,
                                linksAreClickable: parent.options.linksAreClickable)
        }

        /// Färbt den gesamten Text neu ein (Start, Theme- oder Schriftwechsel, Text von außen ersetzt).
        func highlightNow() {
            pendingHighlight?.cancel()
            pendingEdit = nil
            guard let storage = textView?.textStorage else { return }
            lastTokens = highlighter.apply(to: storage)
        }

        /// Färbt nach Texteingaben nur die geänderten Zeilen neu ein.
        func highlightChanges() {
            pendingHighlight?.cancel()
            guard let storage = textView?.textStorage else { return }
            guard let previous = lastTokens, let edit = pendingEdit else {
                highlightNow()
                return
            }
            pendingEdit = nil
            lastTokens = highlighter.apply(to: storage, previous: previous, edit: edit)
        }

        func scheduleHighlight() {
            pendingHighlight?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.highlightChanges() }
            pendingHighlight = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02, execute: work)
        }

        /// Fasst mehrere Änderungen zwischen zwei Durchläufen zu einem Bereich zusammen.
        private func recordEdit(_ range: NSRange, delta: Int) {
            guard let pending = pendingEdit else {
                pendingEdit = (range, delta)
                return
            }
            // Bisherigen Bereich in die Koordinaten nach dieser Änderung übertragen.
            let oldEditEnd = NSMaxRange(range) - delta
            var shifted = pending.range
            if NSMaxRange(shifted) <= range.location {
                // liegt vor der Änderung – unverändert
            } else if shifted.location >= oldEditEnd {
                shifted.location += delta
            } else {
                let start = min(shifted.location, range.location)
                let end = max(NSMaxRange(shifted) + delta, NSMaxRange(range))
                shifted = NSRange(location: start, length: max(0, end - start))
            }
            pendingEdit = (NSUnionRange(shifted, range), pending.delta + delta)
        }

        /// Setzt alle themenabhängigen Eigenschaften der Text View und der Zeilennummern.
        func applyStyle(to textView: NSTextView) {
            let theme = parent.theme
            let font = parent.font
            textView.backgroundColor = theme.backgroundColor
            scrollView?.backgroundColor = theme.backgroundColor
            textView.insertionPointColor = theme.insertionPointColor
            textView.selectedTextAttributes = [.backgroundColor: theme.selectionColor]
            textView.typingAttributes = [.font: font, .foregroundColor: theme.textColor]
            lineNumberView?.backgroundColor = theme.gutterBackgroundColor
            lineNumberView?.textColor = theme.gutterTextColor
            lineNumberView?.fontSize = font.pointSize
            appliedTheme = theme
            appliedFont = font
        }

        /// Zeilennummern, Suchleiste und Schreibhilfen laut Optionen.
        func applyOptions(to textView: NSTextView) {
            let options = parent.options
            gutterConstraint?.constant = options.showsLineNumbers ? parent.gutterWidth : 0
            lineNumberView?.isHidden = !options.showsLineNumbers
            textView.usesFindBar = options.usesFindBar
            textView.isIncrementalSearchingEnabled = options.usesFindBar
            if let value = options.spellChecking { textView.isContinuousSpellCheckingEnabled = value }
            if let value = options.autocorrection { textView.isAutomaticSpellingCorrectionEnabled = value }
            if let value = options.smartQuotes { textView.isAutomaticQuoteSubstitutionEnabled = value }
            if let value = options.textReplacement { textView.isAutomaticTextReplacementEnabled = value }
            appliedOptions = options
        }

        /// Selektiert einen Bereich und scrollt ihn sichtbar, ohne den Fokus zu übernehmen.
        func reveal(_ range: NSRange) {
            // Erst nach dem Layout ausführen, wenn die Text View in einem Fenster hängt.
            DispatchQueue.main.async { [weak self] in
                guard let textView = self?.textView else { return }
                guard NSMaxRange(range) <= (textView.string as NSString).length else { return }
                textView.setSelectedRange(range)
                textView.scrollRangeToVisible(range)
                if textView.window != nil {
                    textView.showFindIndicator(for: range)
                }
            }
        }

        /// Macht die Text View zum First Responder, sobald sie in einem Fenster hängt.
        func focusTextView(retries: Int = 3) {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.parent.autoFocus, let textView = self.textView else { return }
                guard let window = textView.window else {
                    if retries > 0 { self.focusTextView(retries: retries - 1) }
                    return
                }
                if window.firstResponder !== textView {
                    window.makeFirstResponder(textView)
                }
            }
        }
    }
}
