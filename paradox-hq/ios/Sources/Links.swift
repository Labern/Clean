import SwiftUI
import SwiftData
import UIKit

// The places the company lives, each a tap away in its app or on the web. They are rows on the server
// (`links`), so one added or changed here is the same on the site and every device.

extension Shortcut {
    /// The server's names for the marks, and the tiles that draw them.
    nonisolated static let tiles = ["home": "IconPreview-main", "focus": "Logo-Focus", "google": "Logo-Google", "stripe": "Logo-Stripe",
                                    "github": "Logo-GitHub", "claude": "Logo-Claude", "tesla": "Logo-Tesla"]
    var tile: String? { Self.tiles[logo] }

    var routes: [String] {
        apps.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Where Web goes: an http or https address, or nowhere.
    var address: URL? { Self.address(web) }

    /// Where App goes, tried in order.
    var appAddresses: [URL] { routes.compactMap(Self.app) }

    /// What was typed, as an address: "stripe.com" is https://stripe.com. Nil for anything but the web.
    nonisolated static func address(_ typed: String) -> URL? {
        let typed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty, !typed.contains(where: \.isWhitespace) else { return nil }
        guard let url = URL(string: typed.contains("://") ? typed : "https://\(typed)"),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host(), host.contains("."), !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        return url
    }

    /// An app's own address ("stripe://") or a page it has claimed. Never one that calls, writes or runs something.
    nonisolated static func app(_ typed: String) -> URL? {
        guard let url = URL(string: typed), typed.contains("://"), let scheme = url.scheme?.lowercased(),
              !["file", "data", "javascript", "tel", "telprompt", "sms", "mailto", "facetime", "shortcuts"].contains(scheme) else { return nil }
        return url
    }

    /// "paradoxica.co.uk/focus": host and path, without the www.
    var label: String {
        guard let address else { return web.isEmpty ? "No address" : web }
        let host = (address.host() ?? "").replacingOccurrences(of: "www.", with: "", options: .anchored)
        let path = address.path()
        return path.isEmpty || path == "/" ? host : host + path
    }

    /// What every account starts with on the server. Here for the example build and the tests.
    static var usual: [Shortcut] {
        [("Home", "home", "https://paradoxica.co.uk", ""),
         ("Focus", "focus", "https://paradoxica.co.uk/focus", ""),
         ("Google Workspace", "google", "https://admin.google.com", "googlegmail://"),
         ("Stripe", "stripe", "https://dashboard.stripe.com", "https://dashboard.stripe.com/dashboard"),
         ("GitHub", "github", "https://github.com/Labern", "https://github.com/Labern\ngithub://"),
         ("Claude", "claude", "https://claude.ai", "https://claude.ai/new\nclaude://"),
         ("Tesla", "tesla", "https://www.tesla.com/teslaaccount", "https://www.tesla.com/1/app/home\ntesla://")]
            .enumerated().map { Shortcut(title: $1.0, logo: $1.1, web: $1.2, apps: $1.3, order: $0) }
    }
}

struct LinksCard: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Shortcut.order), SortDescriptor(\Shortcut.title)]) private var links: [Shortcut]
    @State private var draft: LinkDraft? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Links")
            Card(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(links) { link in
                        QuickLinkRow(link: link) { draft = LinkDraft(link: link, isNew: false) }
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { draft = LinkDraft(link: link, isNew: false) }
                                if link !== links.first { Button("Move up", systemImage: "arrow.up") { move(link, by: -1) } }
                                if link !== links.last { Button("Move down", systemImage: "arrow.down") { move(link, by: 1) } }
                                Button("Delete", systemImage: "trash", role: .destructive) { withAnimation(.snappy) { context.delete(link) } }
                            }
                        Hairline(inset: 58)
                    }
                    Button {
                        draft = LinkDraft(link: Shortcut(title: "", order: (links.last?.order ?? -1) + 1), isNew: true)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus")
                                .font(Face.at(15, .semibold))
                                .frame(width: 32, height: 32)
                            Text("Add a link")
                            Spacer()
                        }
                        .foregroundStyle(Ink.head)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $draft) { LinkEditor(draft: $0) }
    }

    private func move(_ link: Shortcut, by step: Int) {
        guard let at = links.firstIndex(where: { $0 === link }), links.indices.contains(at + step) else { return }
        var order = links
        order.swapAt(at, at + step)
        withAnimation(.snappy) {
            for (index, one) in order.enumerated() where one.order != index { one.order = index }
        }
    }
}

struct LinkDraft: Identifiable {
    let id = UUID()
    let link: Shortcut
    let isNew: Bool
}

struct LinkEditor: View {
    let draft: LinkDraft
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var web = ""
    @State private var apps = ""

    private var address: URL? { Shortcut.address(web) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $title)
                    TextField("Web address", text: $web)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    if !web.isEmpty, address == nil { Text("That isn't a web address.").foregroundStyle(Ink.amber) }
                }
                Section {
                    TextField("App addresses, one a line", text: $apps, axis: .vertical)
                        .lineLimit(2...6)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Optional. What opens the company's app, such as stripe://")
                }
                if !draft.isNew {
                    Section {
                        Button("Delete", role: .destructive) {
                            context.delete(draft.link)
                            dismiss()
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(draft.isNew ? "New link" : "Link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        draft.link.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        draft.link.web = address?.absoluteString ?? ""
                        draft.link.apps = apps.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }.joined(separator: "\n")
                        if draft.isNew { context.insert(draft.link) }
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || address == nil)
                }
            }
            .onAppear {
                title = draft.link.title
                web = draft.link.web
                apps = draft.link.apps
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// One link: its name and where it goes, with App and Web side by side.
struct QuickLinkRow: View {
    let link: Shortcut
    let edit: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var missing = false

    var body: some View {
        HStack(spacing: 12) {
            Button(action: edit) {
                HStack(spacing: 12) {
                    if let tile = link.tile {
                        LogoTile(name: tile)
                    } else {
                        Text(link.title.prefix(1).uppercased())
                            .font(Face.at(15, .semibold))
                            .foregroundStyle(Ink.body)
                            .frame(width: 32, height: 32)
                            .background(Ink.surface2, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(link.title)
                            .foregroundStyle(Ink.body)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(missing ? "Couldn't open the app" : link.label)
                            .font(Face.style(.caption))
                            .foregroundStyle(missing ? Ink.amber : Ink.muted)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edits the link")
            if !link.appAddresses.isEmpty {
                chip("App", primary: false, action: openApp)
            }
            if let address = link.address {
                chip("Web", primary: link.appAddresses.isEmpty) { openURL(address) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .sensoryFeedback(.warning, trigger: missing) { _, new in new }
    }

    private func chip(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Face.style(.subheadline, .semibold))
                .foregroundStyle(primary ? Ink.buttonInk : Ink.body)
                .padding(.horizontal, 14)
                .frame(minWidth: 56, minHeight: 34)
                .background(primary ? Ink.button : Ink.surface2, in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(link.title), \(title == "App" ? "open the app" : "open the website")")
    }

    private func openApp() {
        open(link.appAddresses[...])
    }

    /// Tries each address in turn and only gives up after the last one.
    private func open(_ routes: ArraySlice<URL>) {
        guard let route = routes.first else {
            withAnimation(.snappy) { missing = true }
            Task {
                try? await Task.sleep(for: .seconds(2.2))
                withAnimation(.snappy) { missing = false }
            }
            return
        }
        // A web address must open the app or nothing: never fall through to Safari.
        let web = route.scheme == "https"
        UIApplication.shared.open(route, options: web ? [.universalLinksOnly: true] : [:]) { opened in
            Task { @MainActor in
                if !opened { open(routes.dropFirst()) }
            }
        }
    }
}
