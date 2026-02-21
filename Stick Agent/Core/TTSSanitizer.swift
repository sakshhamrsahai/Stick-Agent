import Foundation

enum TTSSanitizer {
    static func sanitize(_ text: String) -> String {
        var result = text

        // Strip markdown links [text](url) → text
        if let regex = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\([^\)]+\)"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: "$1"
            )
        }

        // Strip bare URLs
        if let regex = try? NSRegularExpression(pattern: #"https?://[^\s\)\]>]+"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: ""
            )
        }

        // Strip code blocks (```...```)
        if let regex = try? NSRegularExpression(pattern: #"```[\s\S]*?```"#, options: .dotMatchesLineSeparators) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: ""
            )
        }

        // Strip inline code (`...`)
        if let regex = try? NSRegularExpression(pattern: #"`[^`]+`"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: ""
            )
        }

        // Strip markdown formatting: **, *, ##, #
        result = result.replacingOccurrences(of: "**", with: "")
        result = result.replacingOccurrences(of: "__", with: "")
        result = result.replacingOccurrences(of: "##", with: "")
        result = result.replacingOccurrences(of: "#", with: "")

        // Strip bullet markers
        if let regex = try? NSRegularExpression(pattern: #"(?m)^[\s]*[-\*•]\s"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: ""
            )
        }

        // Strip emoji
        result = result.unicodeScalars.filter { !$0.properties.isEmoji || $0.isASCII }.map(String.init).joined()

        // Collapse multiple newlines/spaces
        if let regex = try? NSRegularExpression(pattern: #"\n{3,}"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: "\n\n"
            )
        }
        if let regex = try? NSRegularExpression(pattern: #" {2,}"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: " "
            )
        }

        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func summarize(_ text: String) -> String {
        let clean = sanitize(text)
        guard clean.count > 200 else { return clean }

        // Take first 2-3 sentences
        var count = 0
        var endIndex = clean.startIndex
        for (i, char) in clean.enumerated() {
            if ".!?".contains(char) {
                count += 1
                endIndex = clean.index(clean.startIndex, offsetBy: min(i + 1, clean.count))
                if count >= 3 { break }
            }
        }

        if count >= 2 {
            return String(clean[..<endIndex]) + " ...and more"
        }

        // No sentence boundaries found — truncate at word boundary
        let prefix = String(clean.prefix(200))
        if let lastSpace = prefix.lastIndex(of: " ") {
            return String(prefix[..<lastSpace]) + " ...and more"
        }
        return prefix + " ...and more"
    }
}
