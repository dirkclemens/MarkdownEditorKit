//
//  LineNumberView.swift
//  MarkdownEditorKit
//
//  Zeilennummern links neben der Text View des Editors.
//

import AppKit

final class LineNumberView: NSView {
    weak var textView: NSTextView?
    weak var scrollView: NSScrollView?
    let separatorWidth: CGFloat

    var backgroundColor: NSColor = .controlBackgroundColor {
        didSet { needsDisplay = true }
    }
    var textColor: NSColor = .secondaryLabelColor {
        didSet { needsDisplay = true }
    }
    var fontSize: CGFloat = 14 {
        didSet { needsDisplay = true }
    }

    init(separatorWidth: CGFloat = 1.0) {
        self.separatorWidth = separatorWidth
        super.init(frame: .zero)
        // Seit macOS 14 clippen Views nicht mehr automatisch – ohne das würden Hintergrund
        // und Zeilennummern über angrenzende Views gezeichnet.
        clipsToBounds = true
    }

    override init(frame frameRect: NSRect) {
        self.separatorWidth = 1.0
        super.init(frame: frameRect)
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        self.separatorWidth = 1.0
        super.init(coder: coder)
        clipsToBounds = true
    }

    // Oben links als Ursprung – entspricht dem Koordinatensystem der Text View.
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        backgroundColor.setFill()
        // dirtyRect kann über die eigenen Bounds hinausreichen.
        dirtyRect.intersection(bounds).fill()

        NSColor.separatorColor.setStroke()
        let separatorPath = NSBezierPath()
        let separatorX = bounds.maxX - separatorWidth / 2.0
        separatorPath.move(to: NSPoint(x: separatorX, y: bounds.minY))
        separatorPath.line(to: NSPoint(x: separatorX, y: bounds.maxY))
        separatorPath.lineWidth = separatorWidth
        separatorPath.stroke()

        guard let textView,
              let scrollView,
              let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer,
              let storage = textView.textStorage
        else { return }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
            .foregroundColor: textColor
        ]
        let text = storage.string as NSString
        let visibleRect = scrollView.documentVisibleRect
        let origin = textView.textContainerOrigin
        let visibleContainerRect = visibleRect.offsetBy(dx: -origin.x, dy: -origin.y)

        // Ist die Suchleiste eingeblendet, beginnt der Textbereich weiter unten:
        // Nummern nur neben dem sichtbaren Text zeichnen, nicht neben der Suchleiste.
        // Nur senkrecht begrenzen: Der Textbereich liegt waagerecht rechts neben der Spalte.
        let textArea = convert(scrollView.contentView.frame, from: scrollView)
        NSBezierPath.clip(NSRect(x: bounds.minX, y: textArea.minY, width: bounds.width, height: textArea.height))

        func drawNumber(_ number: Int, in fragmentRect: NSRect) {
            let label = "\(number)" as NSString
            let size = label.size(withAttributes: attributes)
            let y = convert(NSPoint(x: 0, y: fragmentRect.minY + origin.y), from: textView).y
            label.draw(at: NSPoint(x: bounds.width - size.width - 10, y: y), withAttributes: attributes)
        }

        let glyphRange = layoutManager.glyphRange(forBoundingRect: visibleContainerRect, in: textContainer)
        if glyphRange.length > 0 {
            var lineNumber: Int? = nil
            layoutManager.enumerateLineFragments(forGlyphRange: glyphRange) { rect, _, _, fragmentGlyphRange, _ in
                let charIndex = layoutManager.characterIndexForGlyph(at: fragmentGlyphRange.location)
                // Nummer der Zeile vor dem ersten sichtbaren Fragment – nur einmal zählen.
                var current = lineNumber ?? Self.countNewlines(in: text, upTo: charIndex)
                let startsLine = charIndex == 0 || text.character(at: charIndex - 1) == 0x0A
                if startsLine {
                    current += 1
                    drawNumber(current, in: rect)
                }
                lineNumber = current
            }
        }

        // Leere letzte Zeile nach einem abschließenden Zeilenumbruch (oder leeres Dokument).
        let extraRect = layoutManager.extraLineFragmentRect
        if extraRect.height > 0,
           text.length == 0 || text.character(at: text.length - 1) == 0x0A,
           extraRect.intersects(visibleContainerRect) {
            drawNumber(Self.countNewlines(in: text, upTo: text.length) + 1, in: extraRect)
        }
    }

    /// Anzahl der Zeilenumbrüche vor `index`.
    private static func countNewlines(in text: NSString, upTo index: Int) -> Int {
        var count = 0
        var buffer = [unichar](repeating: 0, count: 4096)
        var position = 0
        while position < index {
            let length = min(buffer.count, index - position)
            text.getCharacters(&buffer, range: NSRange(location: position, length: length))
            for i in 0..<length where buffer[i] == 0x0A {
                count += 1
            }
            position += length
        }
        return count
    }
}
