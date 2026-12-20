import SwiftUI

/// Sheet for sending a problem report. The preview shows exactly what will be sent.
struct ReportIssueView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var contact = ""
    @State private var log = ""
    @State private var sending = false
    @State private var sent = false
    @State private var errorText: String?

    private var report: IssueReport { IssueReport(note: note, contact: contact, log: log) }
    private var canSend: Bool {
        !sending && !sent && IssueReporter.isValidEmail(contact)
            && !(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && log.isEmpty)
    }

    private var previewText: String {
        var lines = [
            "App: Plume \(IssueReporter.appVersion)",
            "Platform: macOS \(IssueReporter.osVersion)",
            "Contact: \(contact.trimmingCharacters(in: .whitespaces).isEmpty ? "(none)" : contact)",
            "",
            "Note:",
            note.isEmpty ? "(none)" : note,
            "",
            "Diagnostic log (\(log.split(separator: "\n").count) lines):",
        ]
        lines.append(log.isEmpty ? "(empty)" : log)
        return lines.joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Report an Issue").font(.title3.weight(.semibold))
            Text("Nothing is sent until you press Send Report. The log has names, file names, paths and email addresses removed. Please don't put personal details in the note.")
                .font(.caption).foregroundStyle(.secondary)

            Text("What went wrong?").font(.subheadline.weight(.medium))
            TextEditor(text: $note)
                .font(.body)
                .frame(height: 80)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))

            Text("Your email (optional, only so I can reply)").font(.subheadline.weight(.medium))
            TextField("", text: $contact)
                .textFieldStyle(.roundedBorder)
            if !IssueReporter.isValidEmail(contact) {
                Text("That doesn't look like an email address.").font(.caption).foregroundStyle(.orange)
            }

            Text("What will be sent").font(.subheadline.weight(.medium))
            ScrollView {
                Text(previewText)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .frame(minHeight: 140)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))

            if let errorText { Text(errorText).font(.caption).foregroundStyle(.red) }
            if sent { Text("Sent. Thank you.").font(.caption).foregroundStyle(.green) }

            HStack {
                Spacer()
                Button(sent ? "Close" : "Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                if !sent {
                    Button(sending ? "Sending…" : "Send Report") { send() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canSend)
                }
            }
        }
        .padding(20)
        .frame(width: 520, height: 560)
        .onAppear { log = Diag.exportText() }
    }

    private func send() {
        sending = true
        errorText = nil
        let snapshot = report
        Task {
            let failure = await IssueReporter.send(snapshot)
            sending = false
            if let failure { errorText = failure } else { sent = true }
        }
    }
}
