import Foundation

/// 글자 조각의 역할. 실제 색은 화면 쪽에서 정한다.
enum Style {
    case plain, keyword, string, comment, number, type
    case heading, dim, good, bad, bright
}

struct Span: Equatable {
    var text: String
    var style: Style
}

typealias Line = [Span]

enum Text {
    /// 터미널 기준 글자 폭. 한글과 전각 문자는 두 칸.
    static func width(_ c: Character) -> Int {
        guard let v = c.unicodeScalars.first?.value else { return 0 }
        switch v {
        case 0x1100...0x115F, 0x2E80...0xA4CF, 0xAC00...0xD7A3, 0xF900...0xFAFF, 0xFF00...0xFF60:
            return 2
        default:
            return 1
        }
    }

    static func width(_ s: String) -> Int { s.reduce(0) { $0 + width($1) } }

    /// 단어 단위 줄바꿈. 한 줄보다 긴 단어는 중간에서 자른다.
    static func wrap(_ s: String, columns: Int) -> [String] {
        let limit = max(columns, 2)
        var rows: [String] = []
        var row = ""
        var used = 0
        for word in s.split(separator: " ") {
            let w = width(String(word))
            if used > 0 && used + 1 + w > limit {
                rows.append(row)
                row = ""
                used = 0
            }
            if used > 0 {
                row += " "
                used += 1
            }
            for c in word {
                if used + width(c) > limit {
                    rows.append(row)
                    row = ""
                    used = 0
                }
                row.append(c)
                used += width(c)
            }
        }
        if !row.isEmpty { rows.append(row) }
        return rows
    }

    /// 앞에서부터 count 글자만 남긴다 (타이핑 효과).
    static func prefix(_ line: Line, _ count: Int) -> Line {
        var left = count
        var out: Line = []
        for span in line where left > 0 {
            let part = String(span.text.prefix(left))
            left -= part.count
            out.append(Span(text: part, style: span.style))
        }
        return out
    }
}

/// 한 줄 단위의 간단한 구문 강조.
enum Highlighter {
    private static let keywords: Set<String> = [
        "async", "await", "break", "case", "class", "const", "continue", "def", "default", "defer",
        "else", "except", "export", "extends", "for", "from", "func", "function", "go", "if", "import",
        "in", "interface", "is", "let", "map", "new", "nil", "None", "not", "null", "or", "and", "package",
        "raise", "range", "return", "select", "self", "struct", "this", "throw", "try", "type", "var",
        "while", "with", "yield", "True", "False", "true", "false", "chan", "switch",
        "CREATE", "TABLE", "INDEX", "ON", "NOT", "NULL", "PRIMARY", "KEY", "DEFAULT", "CHECK",
        "FROM", "COPY", "RUN", "CMD", "WORKDIR", "EXPOSE",
    ]

    static func highlight(_ source: String) -> Line {
        let chars = Array(source)
        var out: Line = []
        func add(_ range: Range<Int>, _ style: Style) {
            guard !range.isEmpty else { return }
            let text = String(chars[range])
            if let last = out.last, last.style == style {
                out[out.count - 1].text += text
            } else {
                out.append(Span(text: text, style: style))
            }
        }

        var i = 0
        while i < chars.count {
            let c = chars[i]
            let start = i
            let atWordStart = i == 0 || chars[i - 1] == " "
            let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil

            if (c == "#" && atWordStart) || (atWordStart && c == next && (c == "/" || c == "-")) {
                add(i..<chars.count, .comment)
                break
            } else if c == "\"" || c == "'" || c == "`" {
                i += 1
                while i < chars.count && chars[i] != c { i += chars[i] == "\\" ? 2 : 1 }
                i = min(i + 1, chars.count)
                add(start..<i, .string)
            } else if c.isNumber {
                while i < chars.count && (chars[i].isNumber || chars[i] == "." || chars[i] == "_") { i += 1 }
                add(start..<i, .number)
            } else if c.isLetter || c == "_" {
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_") { i += 1 }
                let word = String(chars[start..<i])
                if keywords.contains(word) {
                    add(start..<i, .keyword)
                } else {
                    add(start..<i, c.isUppercase ? .type : .plain)
                }
            } else {
                i += 1
                add(start..<i, .plain)
            }
        }
        return out
    }
}
