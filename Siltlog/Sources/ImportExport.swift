import Foundation

enum ImportExport {
    // MARK: - CSV

    struct CSVImportResult {
        let words: [Word]
        let error: String?
    }

    static func parseCSV(_ text: String) -> CSVImportResult {
        let rows = parseCSVRows(text)
        guard let first = rows.first, !first.isEmpty else {
            return CSVImportResult(words: [], error: "CSV 内容为空")
        }

        let headerKeys = ["单词", "释义", "例句", "笔记", "标签", "word", "definition", "example", "note", "tags"]
        let lowerFirst = first.map { $0.lowercased() }
        let hasHeader = lowerFirst.contains { headerKeys.contains($0) }

        let dataRows = hasHeader ? Array(rows.dropFirst()) : rows

        var indexMap: [String: Int] = [:]
        if hasHeader {
            for (i, col) in first.enumerated() {
                indexMap[col.lowercased()] = i
            }
        }

        func value(for key: String, in row: [String]) -> String {
            let aliases: [String]
            switch key {
            case "word": aliases = ["word", "单词"]
            case "definition": aliases = ["definition", "释义"]
            case "example": aliases = ["example", "例句"]
            case "note": aliases = ["note", "笔记"]
            case "tags": aliases = ["tags", "标签"]
            default: aliases = [key]
            }
            for alias in aliases {
                if let idx = indexMap[alias.lowercased()], idx < row.count {
                    return row[idx].trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            return ""
        }

        var words: [Word] = []
        for row in dataRows {
            guard row.contains(where: { !$0.isEmpty }) else { continue }
            let term: String
            let definition: String
            let example: String
            let note: String
            let tagsText: String

            if hasHeader {
                term = value(for: "word", in: row)
                definition = value(for: "definition", in: row)
                example = value(for: "example", in: row)
                note = value(for: "note", in: row)
                tagsText = value(for: "tags", in: row)
            } else {
                term = row.count > 0 ? row[0].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                definition = row.count > 1 ? row[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                example = row.count > 2 ? row[2].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                note = row.count > 3 ? row[3].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                tagsText = row.count > 4 ? row[4].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            }

            guard !term.isEmpty, !definition.isEmpty else { continue }
            let tags = tagsText
                .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == ";" || $0 == "；" })
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            words.append(Word(term: term, definition: definition, example: example, note: note, tags: tags))
        }

        if words.isEmpty {
            return CSVImportResult(words: [], error: "没有解析到有效词条")
        }
        return CSVImportResult(words: words, error: nil)
    }

    private static func parseCSVRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(text)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                if ch == "\"" {
                    inQuotes = true
                } else if ch == "," {
                    row.append(field)
                    field = ""
                } else if ch == "\n" || ch == "\r" {
                    if ch == "\r", i + 1 < chars.count, chars[i + 1] == "\n" {
                        i += 1
                    }
                    row.append(field)
                    field = ""
                    rows.append(row)
                    row = []
                } else {
                    field.append(ch)
                }
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    // MARK: - JSON

    static func parseJSON(_ text: String) -> CSVImportResult {
        guard let raw = text.data(using: .utf8) else {
            return CSVImportResult(words: [], error: "无法读取 JSON 内容")
        }
        do {
            let object = try JSONSerialization.jsonObject(with: raw)
            var words: [Word] = []

            func word(from dict: [String: Any]) -> Word? {
                let term = (dict["单词"] as? String) ?? (dict["word"] as? String) ?? ""
                let definition = (dict["释义"] as? String) ?? (dict["definition"] as? String) ?? ""
                guard !term.isEmpty, !definition.isEmpty else { return nil }
                let example = (dict["例句"] as? String) ?? (dict["example"] as? String) ?? ""
                let note = (dict["笔记"] as? String) ?? (dict["note"] as? String) ?? ""
                var tags: [String] = []
                if let t = dict["标签"] as? [String] {
                    tags = t
                } else if let t = dict["tags"] as? [String] {
                    tags = t
                } else if let t = (dict["标签"] as? String) ?? (dict["tags"] as? String) {
                    tags = t.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                }
                return Word(term: term, definition: definition, example: example, note: note, tags: tags)
            }

            if let array = object as? [[String: Any]] {
                for dict in array { if let w = word(from: dict) { words.append(w) } }
            } else if let dict = object as? [String: Any] {
                if let array = dict["words"] as? [[String: Any]] {
                    for item in array { if let w = word(from: item) { words.append(w) } }
                } else if let w = word(from: dict) {
                    words.append(w)
                }
            }

            if words.isEmpty {
                return CSVImportResult(words: [], error: "没有解析到有效词条")
            }
            return CSVImportResult(words: words, error: nil)
        } catch {
            return CSVImportResult(words: [], error: "JSON 解析失败：\(error.localizedDescription)")
        }
    }

    // MARK: - 导出

    static func exportJSON(_ words: [Word]) -> String {
        let array = words.map { word -> [String: Any] in
            [
                "单词": word.term,
                "释义": word.definition,
                "例句": word.example,
                "笔记": word.note,
                "标签": word.tags
            ]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: array, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return text
    }

    static func exportCSV(_ words: [Word]) -> String {
        var lines = ["单词,释义,例句,笔记,标签"]
        for word in words {
            lines.append(escapeCSV(word.term) + "," + escapeCSV(word.definition) + "," + escapeCSV(word.example) + "," + escapeCSV(word.note) + "," + escapeCSV(word.tags.joined(separator: ";")))
        }
        return lines.joined(separator: "\n")
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
