import SwiftUI

// Choosing a new password, as on the site: at least ten characters, typed twice. The one in use is asked for
// first and checked by the server, so an unlocked phone left on a table isn't enough to take the account.

extension CloudSync {
    /// Nil when it was changed; otherwise why not, in words.
    func changePassword(from old: String, to new: String) async -> String? {
        guard available, signedIn, let account else { return "Not signed in to the dashboard." }
        do {
            try await account.changePassword(from: old, to: new)
            return nil
        } catch let error as CloudError {
            return error.message
        } catch {
            return "Couldn't reach the dashboard. Your password hasn't been changed."
        }
    }

    /// Asks the server to email a link for a new password. It answers the same whether or not the address has an account.
    func forgotPassword(_ email: String) async -> String? {
        guard available, let account else { return "This build has no dashboard to sign in to." }
        do {
            try await account.sendReset(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
            return nil
        } catch let error as CloudError {
            return error.message
        } catch {
            return "Couldn't reach the dashboard."
        }
    }
}

struct PasswordSheet: View {
    static let least = 10
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var new = ""
    @State private var again = ""
    @State private var problem = ""
    @State private var busy = false

    static func ready(_ old: String, _ new: String, _ again: String) -> Bool { !old.isEmpty && new.count >= least && new == again && new != old }

    private var said: String {
        if !problem.isEmpty { return problem }
        if !again.isEmpty, again != new { return "The two don't match yet." }
        if !new.isEmpty, new == old { return "That's the one you have now." }
        return "Ten characters or more. It changes on every device."
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { SecureField("Current password", text: $old).textContentType(.password) }
                Section {
                    SecureField("New password", text: $new).textContentType(.newPassword)
                    SecureField("New password again", text: $again).textContentType(.newPassword)
                } footer: {
                    Text(said).foregroundStyle(problem.isEmpty ? Ink.muted : Ink.hazard)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Ink.ground)
            .navigationTitle("Change password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Change", action: change).disabled(busy || !Self.ready(old, new, again))
                }
            }
        }
        .interactiveDismissDisabled(busy)
    }

    private func change() {
        busy = true
        problem = ""
        Task {
            defer { busy = false }
            if let why = await cloud.changePassword(from: old, to: new) { problem = why; return }
            Thud.success()
            dismiss()
        }
    }
}
