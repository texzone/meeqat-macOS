import Foundation

/// A single styled run inside a parsed Markdown block.
public struct MarkdownRun: Hashable, Sendable {
    public let text: String
    public let bold: Bool
    public let italic: Bool
    public let strikethrough: Bool
    public let code: Bool
    public let linkURL: String?

    public init(
        text: String,
        bold: Bool = false,
        italic: Bool = false,
        strikethrough: Bool = false,
        code: Bool = false,
        linkURL: String? = nil
    ) {
        self.text = text
        self.bold = bold
        self.italic = italic
        self.strikethrough = strikethrough
        self.code = code
        self.linkURL = linkURL
    }
}

/// Block-level AST nodes parsed from GitHub Releases Markdown.
public enum MarkdownBlock: Hashable, Sendable {
    case heading(level: Int, runs: [MarkdownRun])
    case paragraph(runs: [MarkdownRun])
    case bulletItem(depth: Int, runs: [MarkdownRun])
    case numberedItem(number: String, depth: Int, runs: [MarkdownRun])
    case blockquote(runs: [MarkdownRun])
    case codeBlock(language: String?, code: String)
    case divider
}

/// Lightweight, dependency-free GitHub Releases Markdown parser shared across UI & tests.
public enum ReleaseNotesMarkdown {
    public static func parse(_ raw: String) -> [MarkdownBlock] {
        let normalized = stripHtmlComments(raw)
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        var blocks: [MarkdownBlock] = []
        var i = 0
        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Fenced code block (``` or ~~~)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                let fence = String(trimmed.prefix(3))
                let lang = trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(fence) {
                        i += 1
                        break
                    }
                    codeLines.append(lines[i])
                    i += 1
                }
                blocks.append(.codeBlock(language: lang.isEmpty ? nil : lang, code: codeLines.joined(separator: "\n")))
                continue
            }

            // Horizontal rule (---, ***, ___)
            if isHorizontalRule(trimmed) {
                blocks.append(.divider)
                i += 1
                continue
            }

            // ATX Heading (# .. ######)
            if let (level, content) = parseHeading(trimmed) {
                blocks.append(.heading(level: level, runs: parseInline(content)))
                i += 1
                continue
            }

            // Blockquote (> ...)
            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while i < lines.count {
                    let qTrim = lines[i].trimmingCharacters(in: .whitespaces)
                    guard qTrim.hasPrefix(">") else { break }
                    var content = String(qTrim.dropFirst())
                    if content.hasPrefix(" ") { content.removeFirst() }
                    quoteLines.append(content)
                    i += 1
                }
                let joined = quoteLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !joined.isEmpty {
                    blocks.append(.blockquote(runs: parseInline(joined)))
                }
                continue
            }

            // Unordered list item (-, *, +)
            if let (depth, content) = parseBulletLine(line) {
                var itemLines = [content]
                i += 1
                while i < lines.count {
                    let next = lines[i]
                    let nextTrim = next.trimmingCharacters(in: .whitespaces)
                    if nextTrim.isEmpty || isBlockBoundary(next, trimmed: nextTrim) {
                        break
                    }
                    itemLines.append(nextTrim)
                    i += 1
                }
                blocks.append(.bulletItem(depth: depth, runs: parseInline(itemLines.joined(separator: " "))))
                continue
            }

            // Ordered list item (1. or 1))
            if let (depth, number, content) = parseNumberedLine(line) {
                var itemLines = [content]
                i += 1
                while i < lines.count {
                    let next = lines[i]
                    let nextTrim = next.trimmingCharacters(in: .whitespaces)
                    if nextTrim.isEmpty || isBlockBoundary(next, trimmed: nextTrim) {
                        break
                    }
                    itemLines.append(nextTrim)
                    i += 1
                }
                blocks.append(.numberedItem(number: number, depth: depth, runs: parseInline(itemLines.joined(separator: " "))))
                continue
            }

            // Paragraph: collect contiguous non-block lines
            var paraLines = [trimmed]
            i += 1
            while i < lines.count {
                let next = lines[i]
                let nextTrim = next.trimmingCharacters(in: .whitespaces)
                if nextTrim.isEmpty || isBlockBoundary(next, trimmed: nextTrim) {
                    break
                }
                paraLines.append(nextTrim)
                i += 1
            }
            blocks.append(.paragraph(runs: parseInline(paraLines.joined(separator: " "))))
        }

        return blocks
    }

    public static func parseInline(_ input: String) -> [MarkdownRun] {
        var result: [MarkdownRun] = []
        parseInlineRecursive(
            Array(input),
            start: 0,
            end: input.count,
            bold: false,
            italic: false,
            strikethrough: false,
            linkURL: nil,
            into: &result
        )
        return coalesce(result)
    }

    /// Formats an ISO-8601 release timestamp (e.g. `2026-12-25T19:35:00Z`) for display.
    public static func formatPublishedDate(_ isoString: String, locale: Locale = .current) -> String? {
        let trimmed = isoString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: trimmed) ?? ISO8601DateFormatter().date(from: trimmed)
        guard let date else { return nil }
        let df = DateFormatter()
        df.locale = locale
        df.dateStyle = .medium
        df.timeStyle = .none
        return df.string(from: date)
    }

    // MARK: - Block Helpers

    private static func stripHtmlComments(_ text: String) -> String {
        text.replacingOccurrences(of: #"<!--[\s\S]*?-->"#, with: "", options: .regularExpression)
    }

    private static func isBlockBoundary(_ line: String, trimmed: String) -> Bool {
        if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") { return true }
        if isHorizontalRule(trimmed) { return true }
        if parseHeading(trimmed) != nil { return true }
        if trimmed.hasPrefix(">") { return true }
        if parseBulletLine(line) != nil { return true }
        if parseNumberedLine(line) != nil { return true }
        return false
    }

    private static func isHorizontalRule(_ trimmed: String) -> Bool {
        let stripped = trimmed.filter { $0 != " " && $0 != "\t" }
        guard stripped.count >= 3, let first = stripped.first, (first == "-" || first == "*" || first == "_") else {
            return false
        }
        return stripped.allSatisfy { $0 == first }
    }

    private static func parseHeading(_ trimmed: String) -> (Int, String)? {
        var count = 0
        for ch in trimmed {
            if ch == "#" { count += 1 } else { break }
        }
        guard (1...6).contains(count) else { return nil }
        let rest = trimmed.dropFirst(count)
        guard rest.first == " " || rest.first == "\t" else { return nil }
        var content = rest.trimmingCharacters(in: .whitespaces)
        while content.hasSuffix("#") {
            let withoutHash = content.dropLast()
            if withoutHash.last == " " || withoutHash.last == "\t" || withoutHash.isEmpty {
                content = withoutHash.trimmingCharacters(in: .whitespaces)
            } else {
                break
            }
        }
        return (count, content)
    }

    private static func leadingIndentDepth(_ line: String) -> (depth: Int, remainder: Substring) {
        var spaces = 0
        var idx = line.startIndex
        while idx < line.endIndex {
            let ch = line[idx]
            if ch == " " { spaces += 1 }
            else if ch == "\t" { spaces += 2 }
            else { break }
            idx = line.index(after: idx)
        }
        return (min(spaces / 2, 2), line[idx...])
    }

    private static func parseBulletLine(_ line: String) -> (depth: Int, content: String)? {
        let (depth, rest) = leadingIndentDepth(line)
        guard let marker = rest.first, marker == "-" || marker == "*" || marker == "+" else { return nil }
        let afterMarker = rest.dropFirst()
        guard afterMarker.first == " " || afterMarker.first == "\t" else { return nil }
        let content = afterMarker.trimmingCharacters(in: .whitespaces)
        return content.isEmpty ? nil : (depth, content)
    }

    private static func parseNumberedLine(_ line: String) -> (depth: Int, number: String, content: String)? {
        let (depth, rest) = leadingIndentDepth(line)
        var digits = ""
        var idx = rest.startIndex
        while idx < rest.endIndex, rest[idx].isASCII && rest[idx].isNumber {
            digits.append(rest[idx])
            idx = rest.index(after: idx)
        }
        guard !digits.isEmpty, digits.count <= 3, idx < rest.endIndex else { return nil }
        let sep = rest[idx]
        guard sep == "." || sep == ")" else { return nil }
        let afterSep = rest.index(after: idx)
        guard afterSep < rest.endIndex, rest[afterSep] == " " || rest[afterSep] == "\t" else { return nil }
        let content = rest[rest.index(after: afterSep)...].trimmingCharacters(in: .whitespaces)
        return content.isEmpty ? nil : (depth, digits, content)
    }

    // MARK: - Inline Parser

    private static func parseInlineRecursive(
        _ chars: [Character],
        start: Int,
        end: Int,
        bold: Bool,
        italic: Bool,
        strikethrough: Bool,
        linkURL: String?,
        into out: inout [MarkdownRun]
    ) {
        var buf = ""
        func flush() {
            if !buf.isEmpty {
                out.append(MarkdownRun(text: buf, bold: bold, italic: italic, strikethrough: strikethrough, code: false, linkURL: linkURL))
                buf.removeAll(keepingCapacity: true)
            }
        }

        var i = start
        while i < end {
            let ch = chars[i]

            // Backslash escape for Markdown punctuation
            if ch == "\\", i + 1 < end, isEscapable(chars[i + 1]) {
                buf.append(chars[i + 1])
                i += 2
                continue
            }

            // Inline code (`...`)
            if ch == "`" {
                var tickCount = 0
                while i + tickCount < end, chars[i + tickCount] == "`" { tickCount += 1 }
                let codeStart = i + tickCount
                if let closeIdx = findClosingTicks(chars, from: codeStart, end: end, count: tickCount) {
                    flush()
                    let rawCode = String(chars[codeStart..<closeIdx]).trimmingCharacters(in: .whitespaces)
                    if !rawCode.isEmpty {
                        out.append(MarkdownRun(text: rawCode, bold: bold, italic: italic, strikethrough: strikethrough, code: true, linkURL: linkURL))
                    }
                    i = closeIdx + tickCount
                    continue
                }
            }

            // Markdown link [label](url)
            if ch == "[", linkURL == nil, let (labelEnd, url, afterLink) = parseLink(chars, from: i, end: end) {
                flush()
                let safeUrl = isSafeWebURL(url) ? url : nil
                parseInlineRecursive(
                    chars,
                    start: i + 1,
                    end: labelEnd,
                    bold: bold,
                    italic: italic,
                    strikethrough: strikethrough,
                    linkURL: safeUrl,
                    into: &out
                )
                i = afterLink
                continue
            }

            // Bare https:// URL
            if ch == "h", linkURL == nil, let (url, afterUrl) = parseBareURL(chars, from: i, end: end) {
                flush()
                out.append(MarkdownRun(text: friendlyURLLabel(url), bold: bold, italic: italic, strikethrough: strikethrough, code: false, linkURL: url))
                i = afterUrl
                continue
            }

            // Bold + italic (***...*** or ___...___)
            if (ch == "*" || ch == "_"), i + 2 < end, chars[i + 1] == ch, chars[i + 2] == ch,
               canOpenEmphasis(chars, at: i, delim: ch, start: start) {
                if let close = findClosingDelimiter(chars, from: i + 3, end: end, delim: ch, count: 3) {
                    flush()
                    parseInlineRecursive(chars, start: i + 3, end: close, bold: true, italic: true, strikethrough: strikethrough, linkURL: linkURL, into: &out)
                    i = close + 3
                    continue
                }
            }

            // Bold (**...** or __...__)
            if (ch == "*" || ch == "_"), i + 1 < end, chars[i + 1] == ch,
               canOpenEmphasis(chars, at: i, delim: ch, start: start) {
                if let close = findClosingDelimiter(chars, from: i + 2, end: end, delim: ch, count: 2) {
                    flush()
                    parseInlineRecursive(chars, start: i + 2, end: close, bold: true, italic: italic, strikethrough: strikethrough, linkURL: linkURL, into: &out)
                    i = close + 2
                    continue
                }
            }

            // Strikethrough (~~...~~)
            if ch == "~", i + 1 < end, chars[i + 1] == "~" {
                if let close = findClosingDelimiter(chars, from: i + 2, end: end, delim: "~", count: 2) {
                    flush()
                    parseInlineRecursive(chars, start: i + 2, end: close, bold: bold, italic: italic, strikethrough: true, linkURL: linkURL, into: &out)
                    i = close + 2
                    continue
                }
            }

            // Italic (*...* or _..._)
            if (ch == "*" || ch == "_"),
               canOpenEmphasis(chars, at: i, delim: ch, start: start),
               i + 1 < end, !chars[i + 1].isWhitespace {
                if let close = findClosingDelimiter(chars, from: i + 1, end: end, delim: ch, count: 1) {
                    flush()
                    parseInlineRecursive(chars, start: i + 1, end: close, bold: bold, italic: true, strikethrough: strikethrough, linkURL: linkURL, into: &out)
                    i = close + 1
                    continue
                }
            }

            buf.append(ch)
            i += 1
        }
        flush()
    }

    private static func isEscapable(_ ch: Character) -> Bool {
        "\\`*_{}[]()#+-.!~>".contains(ch)
    }

    private static func canOpenEmphasis(_ chars: [Character], at index: Int, delim: Character, start: Int) -> Bool {
        if delim == "_" && index > start && chars[index - 1].isLetter || (delim == "_" && index > start && chars[index - 1].isNumber) {
            return false
        }
        return true
    }

    private static func findClosingTicks(_ chars: [Character], from start: Int, end: Int, count: Int) -> Int? {
        var i = start
        while i + count <= end {
            if chars[i] == "`" {
                var n = 0
                while i + n < end, chars[i + n] == "`" { n += 1 }
                if n == count { return i }
                i += n
                continue
            }
            i += 1
        }
        return nil
    }

    private static func findClosingDelimiter(_ chars: [Character], from start: Int, end: Int, delim: Character, count: Int) -> Int? {
        var i = start
        while i + count <= end {
            if chars[i] == "\\" {
                i += 2
                continue
            }
            if chars[i] == "`" {
                var n = 0
                while i + n < end, chars[i + n] == "`" { n += 1 }
                if let close = findClosingTicks(chars, from: i + n, end: end, count: n) {
                    i = close + n
                    continue
                }
            }
            var matches = true
            for k in 0..<count where chars[i + k] != delim {
                matches = false
                break
            }
            if matches && i > start && !chars[i - 1].isWhitespace {
                // Prevent _ closing mid-word (e.g. foo_bar_baz)
                if delim == "_", i + count < end, (chars[i + count].isLetter || chars[i + count].isNumber) {
                    i += 1
                    continue
                }
                return i
            }
            i += 1
        }
        return nil
    }

    private static func parseLink(_ chars: [Character], from start: Int, end: Int) -> (labelEnd: Int, url: String, afterLink: Int)? {
        var depth = 0
        var i = start
        var labelEnd: Int? = nil
        while i < end {
            if chars[i] == "\\" { i += 2; continue }
            if chars[i] == "[" { depth += 1 }
            else if chars[i] == "]" {
                depth -= 1
                if depth == 0 {
                    labelEnd = i
                    break
                }
            }
            i += 1
        }
        guard let closeBracket = labelEnd, closeBracket > start + 1, closeBracket + 1 < end, chars[closeBracket + 1] == "(" else {
            return nil
        }
        var pDepth = 0
        var j = closeBracket + 2
        while j < end {
            if chars[j] == "(" { pDepth += 1 }
            else if chars[j] == ")" {
                if pDepth == 0 {
                    let url = String(chars[(closeBracket + 2)..<j]).trimmingCharacters(in: .whitespaces)
                    guard !url.isEmpty else { return nil }
                    return (closeBracket, url, j + 1)
                }
                pDepth -= 1
            } else if chars[j].isWhitespace {
                return nil
            }
            j += 1
        }
        return nil
    }

    private static func parseBareURL(_ chars: [Character], from start: Int, end: Int) -> (url: String, after: Int)? {
        let prefixHttps = Array("https://")
        guard start + prefixHttps.count < end else { return nil }
        for k in 0..<prefixHttps.count where chars[start + k] != prefixHttps[k] {
            return nil
        }
        var j = start + prefixHttps.count
        while j < end && !chars[j].isWhitespace && chars[j] != ")" && chars[j] != "]" && chars[j] != ">" {
            j += 1
        }
        while j > start + prefixHttps.count && ".,;:!?".contains(chars[j - 1]) {
            j -= 1
        }
        let url = String(chars[start..<j])
        return url.count > prefixHttps.count ? (url, j) : nil
    }

    private static func isSafeWebURL(_ raw: String) -> Bool {
        let lower = raw.lowercased()
        return lower.hasPrefix("https://") || lower.hasPrefix("http://")
    }

    private static func friendlyURLLabel(_ url: String) -> String {
        if let idx = url.range(of: "/compare/") {
            return String(url[idx.upperBound...])
        }
        return url
    }

    private static func coalesce(_ runs: [MarkdownRun]) -> [MarkdownRun] {
        var merged: [MarkdownRun] = []
        for run in runs where !run.text.isEmpty {
            if let last = merged.last,
               last.bold == run.bold,
               last.italic == run.italic,
               last.strikethrough == run.strikethrough,
               last.code == run.code,
               last.linkURL == run.linkURL {
                merged[merged.count - 1] = MarkdownRun(
                    text: last.text + run.text,
                    bold: last.bold,
                    italic: last.italic,
                    strikethrough: last.strikethrough,
                    code: last.code,
                    linkURL: last.linkURL
                )
            } else {
                merged.append(run)
            }
        }
        return merged
    }
}
