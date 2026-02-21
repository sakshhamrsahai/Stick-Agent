import Foundation

enum ContentBlock: Identifiable {
    case text(String)
    case heading(String, level: Int)
    case bulletList([String])
    case numberedList([String])
    case link(url: String, displayText: String?)
    case keyValue([(key: String, value: String)])
    case codeBlock(String)

    var id: String {
        switch self {
        case .text(let s): return "text-\(s.hashValue)"
        case .heading(let s, _): return "heading-\(s.hashValue)"
        case .bulletList(let items): return "bullets-\(items.hashValue)"
        case .numberedList(let items): return "numbered-\(items.hashValue)"
        case .link(let url, _): return "link-\(url.hashValue)"
        case .keyValue(let pairs): return "kv-\(pairs.map(\.key).hashValue)"
        case .codeBlock(let s): return "code-\(s.hashValue)"
        }
    }
}

enum ContentParser {
    static func parse(_ text: String) -> [ContentBlock] {
        let lines = text.components(separatedBy: "\n")
        var blocks: [ContentBlock] = []
        var pendingBullets: [String] = []
        var pendingNumbered: [String] = []
        var pendingKV: [(key: String, value: String)] = []
        var pendingText: [String] = []
        var inCodeBlock = false
        var codeLines: [String] = []

        func flushText() {
            guard !pendingText.isEmpty else { return }
            let joined = pendingText.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                // Extract inline links from text
                let (cleaned, links) = extractLinks(from: joined)
                if !cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    blocks.append(.text(cleaned))
                }
                blocks.append(contentsOf: links)
            }
            pendingText = []
        }

        func flushBullets() {
            guard !pendingBullets.isEmpty else { return }
            blocks.append(.bulletList(pendingBullets))
            pendingBullets = []
        }

        func flushNumbered() {
            guard !pendingNumbered.isEmpty else { return }
            blocks.append(.numberedList(pendingNumbered))
            pendingNumbered = []
        }

        func flushKV() {
            guard !pendingKV.isEmpty else { return }
            blocks.append(.keyValue(pendingKV))
            pendingKV = []
        }

        func flushAll() {
            flushText()
            flushBullets()
            flushNumbered()
            flushKV()
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Code block toggle
            if trimmed.hasPrefix("```") {
                if inCodeBlock {
                    blocks.append(.codeBlock(codeLines.joined(separator: "\n")))
                    codeLines = []
                    inCodeBlock = false
                } else {
                    flushAll()
                    inCodeBlock = true
                }
                continue
            }

            if inCodeBlock {
                codeLines.append(line)
                continue
            }

            // Empty line — flush current accumulations
            if trimmed.isEmpty {
                flushBullets()
                flushNumbered()
                flushKV()
                pendingText.append("")
                continue
            }

            // Heading
            if trimmed.hasPrefix("# ") || trimmed.hasPrefix("## ") || trimmed.hasPrefix("### ") {
                flushAll()
                let level = trimmed.prefix(while: { $0 == "#" }).count
                let content = String(trimmed.dropFirst(level)).trimmingCharacters(in: .whitespaces)
                blocks.append(.heading(content, level: level))
                continue
            }

            // Bullet list
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                flushText()
                flushNumbered()
                flushKV()
                let item = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                pendingBullets.append(item)
                continue
            }

            // Numbered list
            if let match = trimmed.range(of: #"^\d+[\.\)]\s"#, options: .regularExpression) {
                flushText()
                flushBullets()
                flushKV()
                let item = String(trimmed[match.upperBound...]).trimmingCharacters(in: .whitespaces)
                pendingNumbered.append(item)
                continue
            }

            // Key: Value pattern (only if no bullets/numbers accumulating)
            if pendingBullets.isEmpty && pendingNumbered.isEmpty,
               let colonRange = trimmed.range(of: ": "),
               trimmed.distance(from: trimmed.startIndex, to: colonRange.lowerBound) <= 30 {
                let key = String(trimmed[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespaces)
                let value = String(trimmed[colonRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                // Only treat as KV if key looks like a label (no spaces beyond a reasonable label)
                if !key.isEmpty && !key.contains("  ") && key.count <= 30 {
                    flushText()
                    pendingKV.append((key: key, value: value))
                    continue
                }
            }

            // Default: plain text
            flushBullets()
            flushNumbered()
            flushKV()
            pendingText.append(trimmed)
        }

        // Close unclosed code block
        if inCodeBlock && !codeLines.isEmpty {
            blocks.append(.codeBlock(codeLines.joined(separator: "\n")))
        }

        flushAll()
        return blocks
    }

    // MARK: - Link Extraction

    private static func extractLinks(from text: String) -> (cleaned: String, links: [ContentBlock]) {
        var cleaned = text
        var links: [ContentBlock] = []

        // Markdown links: [text](url)
        let mdPattern = #"\[([^\]]+)\]\((https?://[^\s\)]+)\)"#
        if let regex = try? NSRegularExpression(pattern: mdPattern) {
            let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches.reversed() {
                guard let fullRange = Range(match.range, in: cleaned),
                      let textRange = Range(match.range(at: 1), in: text),
                      let urlRange = Range(match.range(at: 2), in: text) else { continue }
                let displayText = String(text[textRange])
                let url = String(text[urlRange])
                links.insert(.link(url: url, displayText: displayText), at: 0)
                cleaned.replaceSubrange(fullRange, with: displayText)
            }
        }

        // Bare URLs
        let urlPattern = #"https?://[^\s\)\]>]+"#
        if let regex = try? NSRegularExpression(pattern: urlPattern) {
            let matches = regex.matches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned))
            for match in matches.reversed() {
                guard let range = Range(match.range, in: cleaned) else { continue }
                let url = String(cleaned[range])
                links.insert(.link(url: url, displayText: nil), at: 0)
                cleaned.replaceSubrange(range, with: "")
            }
        }

        return (cleaned, links)
    }
}
