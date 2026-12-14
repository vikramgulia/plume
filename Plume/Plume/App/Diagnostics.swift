import Foundation

/// Lightweight file-based diagnostics for the recording pipeline.
/// Written to the app’s private tmp directory so failures can be diagnosed
/// without console access. Lines are redacted as they are written and again before any export,
/// so the log never needs to hold names, file names or paths.
enum Diag {
    static let url = PathGuard.appTempDirectory.appendingPathComponent("plume-diagnostics.log")
    private static let queue = DispatchQueue(label: "com.plume.diag")
    private static let maxBytes = 1_000_000
    private static var writes = 0

    static func log(_ msg: String) {
        queue.async {
            let stamp = ISO8601DateFormatter().string(from: Date())
            let line = "\(stamp) \(DiagRedactor.redact(msg))\n"
            if let h = FileHandle(forWritingAtPath: url.path) {
                h.seekToEndOfFile()
                try? h.write(contentsOf: line.data(using: .utf8) ?? Data())
                try? h.close()
            } else {
                try? line.write(to: url, atomically: true, encoding: .utf8)
            }
            writes += 1
            if writes % 200 == 0 { trimIfNeeded() }
        }
    }

    /// Keeps the newest half of the log once it passes about 1 MB.
    private static func trimIfNeeded() {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int,
              size > maxBytes,
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        let kept = lines.suffix(lines.count / 2).joined(separator: "\n") + "\n"
        try? kept.write(to: url, atomically: true, encoding: .utf8)
    }

    /// The newest lines, re-sanitised: anything older builds wrote (names, file names) is removed.
    static func exportText(maxLines: Int = 1500) -> String {
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        return DiagRedactor.sanitizeLog(text, maxLines: maxLines)
    }
}

/// Pure text rules for keeping identifying details out of diagnostics.
enum DiagRedactor {
    /// Line tags that are allowed to leave the device. Everything else is dropped.
    static let allowedTags: Set<String> = ["MIC", "SCK", "WRITER", "REC", "DIAR", "SPEAKER", "HOTKEY", "LIVE"]

    /// Removes paths, e-mail addresses, quoted text and file names from one message.
    static func redact(_ message: String) -> String {
        var s = message
        let rules: [(String, String)] = [
            (#"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#, "<email>"),
            (#"(/[^/\s'\"]+){2,}/?"#, "<path>"),
            (#"~/[^\s'\"]*"#, "<path>"),
            (#"'[^']*'"#, "'<text>'"),
            (#""[^"]*""#, "\"<text>\""),
            (#"[\w \-.]+\.(m4a|wav|mp3|aac|caf|txt|json|mp4|mov)\b"#, "<file>"),
        ]
        for (pattern, replacement) in rules {
            s = s.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        return s
    }

    /// Keeps only recognised lines (timestamp + tag), redacts each, returns the newest `maxLines`.
    static func sanitizeLog(_ text: String, maxLines: Int) -> String {
        var out: [String] = []
        for raw in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = raw.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, parts[0].count <= 25, allowedTags.contains(String(parts[1])) else { continue }
            out.append("\(parts[0]) \(parts[1]) \(redact(String(parts[2])))")
        }
        return out.suffix(maxLines).joined(separator: "\n")
    }
}
