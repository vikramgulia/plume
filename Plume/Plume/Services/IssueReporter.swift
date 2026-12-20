import Foundation

/// Sends a problem report to vikramgulia.com, which emails it to the developer.
/// Called only when the user presses Send Report; nothing is ever sent automatically.
struct IssueReport {
    var note: String
    var contact: String
    var log: String
}

enum IssueReporter {
    static let endpoint = URL(string: "https://vikramgulia.com/api/report")!
    /// Public identifier for this app, not a secret.
    static let appKey = "plume-public-v1"

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static var osVersion: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    /// The exact JSON that will be sent. The preview in the sheet shows this text.
    static func payload(_ report: IssueReport) -> [String: String] {
        var body: [String: String] = [
            "app": "plume",
            "appKey": appKey,
            "appVersion": appVersion,
            "platform": "macos",
            "osVersion": osVersion,
            "note": String(report.note.prefix(4000)),
            "log": report.log,
        ]
        let contact = report.contact.trimmingCharacters(in: .whitespacesAndNewlines)
        if !contact.isEmpty { body["contact"] = contact }
        return body
    }

    static func isValidEmail(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty || t.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
    }

    /// Returns nil on success, or a message to show the user.
    static func send(_ report: IssueReport) async -> String? {
        var request = URLRequest(url: endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload(report))
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return "No response from the server." }
            if http.statusCode == 200 { return nil }
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = obj["error"] as? String { return message }
            return "The server returned status \(http.statusCode)."
        } catch {
            return "Couldn't reach the server. Check your connection and try again."
        }
    }
}
