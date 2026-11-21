//
//  EditorOptions.swift
//  MarkdownEditorKit
//

import Foundation

/// Einstellungen, die das Verhalten der Text View im Editor bestimmen.
public struct EditorOptions: Equatable, Sendable {
    /// Zeilennummern links vom Text.
    public var showsLineNumbers: Bool
    /// Systemeigene Suchleiste mit Ersetzen (⌘F, ⌥⌘F, ⌘G …). Die Menübefehle dazu
    /// stellt die App bereit (`performTextFinderAction(_:)` der Text View).
    public var usesFindBar: Bool
    /// URLs (http, https, mailto) lassen sich im Editor anklicken.
    public var linksAreClickable: Bool
    /// Schreibhilfen der Text View; `nil` lässt die Voreinstellung von AppKit unverändert.
    public var spellChecking: Bool?
    public var autocorrection: Bool?
    public var smartQuotes: Bool?
    public var textReplacement: Bool?

    public init(showsLineNumbers: Bool = false,
                usesFindBar: Bool = false,
                linksAreClickable: Bool = false,
                spellChecking: Bool? = nil,
                autocorrection: Bool? = nil,
                smartQuotes: Bool? = nil,
                textReplacement: Bool? = nil) {
        self.showsLineNumbers = showsLineNumbers
        self.usesFindBar = usesFindBar
        self.linksAreClickable = linksAreClickable
        self.spellChecking = spellChecking
        self.autocorrection = autocorrection
        self.smartQuotes = smartQuotes
        self.textReplacement = textReplacement
    }
}

/// Ein Bereich, der im Editor ausgewählt und sichtbar gemacht wird, ohne den Fokus
/// zu übernehmen (z. B. der aktuelle Suchtreffer). Eine neue `id` löst die Markierung
/// auch für denselben Bereich erneut aus.
public struct MarkdownEditorHighlight: Equatable, Sendable {
    public let id: UUID
    public let range: NSRange

    public init(id: UUID = UUID(), range: NSRange) {
        self.id = id
        self.range = range
    }
}
