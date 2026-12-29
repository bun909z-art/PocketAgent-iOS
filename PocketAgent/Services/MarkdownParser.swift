import Foundation

/// Lightweight Markdown block representation optimized for streaming SwiftUI chat rendering.
enum MarkdownBlock: Identifiable, Equatable, Sendable {
    case paragraph(id: Int, text: String)
    case heading(id: Int, level: Int, text: String)
    case code(id: Int, language: String, code: String)
    case quote(id: Int, text: String)
    case bulletItem(id: Int, text: String)
    case numberedItem(id: Int, number: String, text: String)
    case divider(id: Int)

    var id: Int {
        switch self {
        case .paragraph(let id, _),
             .heading(let id, _, _),
             .code(let id, _, _),
             .quote(let id, _),
             .bulletItem(let id, _),
             .numberedItem(let id, _, _),
             .divider(let id):
            return id
        }
    }
}

/// Deterministic, streaming-safe Markdown block parser supporting fenced code blocks,
/// headings, blockquotes, lists, dividers, and rich inline paragraphs.
enum MarkdownBlockParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        guard !source.isEmpty else { return [] }

        let lines = source.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var nextID = 0

        var inCodeFence = false
        var codeLanguage = ""
        var codeLines: [String] = []
        var paragraphLines: [String] = []

        func flushParagraph() {
            guard !paragraphLines.isEmpty else { return }
            let joined = paragraphLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                blocks.append(.paragraph(id: nextID, text: joined))
                nextID += 1
            }
            paragraphLines.removeAll()
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if inCodeFence {
                if trimmed.hasPrefix("```") {
                    blocks.append(.code(id: nextID, language: codeLanguage, code: codeLines.joined(separator: "\n")))
                    nextID += 1
                    inCodeFence = false
                    codeLanguage = ""
                    codeLines.removeAll()
                } else {
                    codeLines.append(line)
                }
                continue
            }

            if trimmed.hasPrefix("```") {
                flushParagraph()
                inCodeFence = true
                codeLanguage = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                continue
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushParagraph()
                blocks.append(.divider(id: nextID))
                nextID += 1
                continue
            }

            if let heading = parseHeading(trimmed) {
                flushParagraph()
                blocks.append(.heading(id: nextID, level: heading.level, text: heading.text))
                nextID += 1
                continue
            }

            if trimmed.hasPrefix("> ") || trimmed == ">" {
                flushParagraph()
                let quoteText = trimmed.hasPrefix("> ") ? String(trimmed.dropFirst(2)) : ""
                blocks.append(.quote(id: nextID, text: quoteText))
                nextID += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                flushParagraph()
                let itemText = String(trimmed.dropFirst(2))
                blocks.append(.bulletItem(id: nextID, text: itemText))
                nextID += 1
                continue
            }

            if let numbered = parseNumberedItem(trimmed) {
                flushParagraph()
                blocks.append(.numberedItem(id: nextID, number: numbered.number, text: numbered.text))
                nextID += 1
                continue
            }

            paragraphLines.append(line)
        }

        if inCodeFence {
            // Gracefully render still-streaming unclosed code blocks.
            blocks.append(.code(id: nextID, language: codeLanguage, code: codeLines.joined(separator: "\n")))
        } else {
            flushParagraph()
        }

        return blocks
    }

    private static func parseHeading(_ line: String) -> (level: Int, text: String)? {
        var hashes = 0
        for char in line {
            if char == "#" {
                hashes += 1
            } else {
                break
            }
        }
        guard (1...6).contains(hashes) else { return nil }
        let rest = String(line.dropFirst(hashes))
        guard rest.hasPrefix(" ") else { return nil }
        return (hashes, rest.trimmingCharacters(in: .whitespaces))
    }

    private static func parseNumberedItem(_ line: String) -> (number: String, text: String)? {
        guard let dotIndex = line.firstIndex(of: ".") else { return nil }
        let prefix = line[..<dotIndex]
        guard !prefix.isEmpty, prefix.allSatisfy(\.isNumber) else { return nil }
        let afterDot = line.index(after: dotIndex)
        guard afterDot < line.endIndex, line[afterDot] == " " else { return nil }
        let body = String(line[line.index(after: afterDot)...]).trimmingCharacters(in: .whitespaces)
        return (String(prefix), body)
    }
}
