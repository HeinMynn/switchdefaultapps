import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Association: Hashable {
    case scheme(String)
    case contentType(UTType)

    init?(scheme input: String) {
        let scheme = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard scheme.wholeMatch(of: /[a-z][a-z0-9+.-]*/) != nil else { return nil }
        self = .scheme(scheme)
    }

    init?(schemeOrLink input: String) {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let scheme = value.prefix { $0 != ":" }
        self.init(scheme: String(scheme))
    }

    init?(fileType input: String) {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let tag = value.hasPrefix(".") ? String(value.dropFirst()) : value
        guard tag.wholeMatch(of: /[a-zA-Z0-9][a-zA-Z0-9_+.-]*/) != nil else { return nil }
        if tag.contains("."), !value.hasPrefix(".") {
            guard let type = UTType(tag) else { return nil }
            self = .contentType(type)
        } else if let type = UTType(filenameExtension: tag) {
            self = .contentType(type)
        } else {
            return nil
        }
    }

    var identifier: String {
        switch self {
        case .scheme(let scheme): scheme
        case .contentType(let type): type.identifier
        }
    }

    var title: String {
        switch self {
        case .scheme("http"): "HTTP links"
        case .scheme("https"): "HTTPS links"
        case .scheme("mailto"): "Email links"
        case .scheme("ftp"): "FTP links"
        case .scheme("im"): "Instant Messaging links"
        case .scheme("news"): "News links"
        case .scheme("rss"): "RSS links"
        case .scheme("tg"): "Telegram links"
        case .scheme(let scheme): "\(scheme) links"
        case .contentType(let type): type.localizedDescription ?? type.identifier
        }
    }

    var detail: String {
        switch self {
        case .scheme("mailto"): "mailto:"
        case .scheme(let scheme): "\(scheme)://"
        case .contentType(let type):
            if let ext = type.preferredFilenameExtension {
                ".\(ext) · \(type.identifier)"
            } else {
                type.identifier
            }
        }
    }

    var storageKey: String {
        switch self {
        case .scheme(let scheme): "scheme:\(scheme)"
        case .contentType(let type): "type:\(type.identifier)"
        }
    }

    init?(storageKey: String) {
        if storageKey.hasPrefix("scheme:") {
            self.init(scheme: String(storageKey.dropFirst(7)))
        } else if storageKey.hasPrefix("type:"), let type = UTType(String(storageKey.dropFirst(5))) {
            self = .contentType(type)
        } else {
            return nil
        }
    }

    private func probe(for scheme: String) -> URL {
        if scheme == "mailto" {
            return URL(string: "mailto:example@example.com")!
        }
        return URL(string: "\(scheme)://example.com")!
    }

    var defaultApplication: URL? {
        switch self {
        case .scheme(let scheme):
            NSWorkspace.shared.urlForApplication(toOpen: probe(for: scheme))
        case .contentType(let type):
            NSWorkspace.shared.urlForApplication(toOpen: type)
        }
    }

    @MainActor var candidates: [URL] {
        switch self {
        case .scheme(let scheme):
            NSWorkspace.shared.urlsForApplications(toOpen: probe(for: scheme))
        case .contentType(let type):
            NSWorkspace.shared.urlsForApplications(toOpen: type)
        }
    }

    @MainActor func setDefault(to application: URL) async throws {
        switch self {
        case .scheme(let scheme):
            try await NSWorkspace.shared.setDefaultApplication(at: application, toOpenURLsWithScheme: scheme)
        case .contentType(let type):
            try await NSWorkspace.shared.setDefaultApplication(at: application, toOpen: type)
        }
    }
}

func applicationPickerLabels(for applications: [URL]) -> [URL: String] {
    let byName = Dictionary(grouping: applications, by: \.applicationName)
    return Dictionary(uniqueKeysWithValues: applications.map { app in
        let name = app.applicationName
        let label = (byName[name]?.count ?? 0) > 1
            ? "\(name) — \(app.deletingLastPathComponent().path)"
            : name
        return (app, label)
    })
}

extension URL {
    var applicationName: String {
        FileManager.default.displayName(atPath: path).replacingOccurrences(
            of: #"\.app$"#, with: "", options: .regularExpression
        )
    }
}

@main
struct SwitchDefaultApps: App {
    var body: some Scene {
        Window("Switch Default Apps", id: "defaults") {
            DefaultsView()
                .background(WindowTitleHider())
        }
        .defaultSize(width: 960, height: 660)
    }
}


private struct WindowTitleHider: NSViewRepresentable {
    func makeNSView(context: Context) -> TitleHidingView {
        TitleHidingView()
    }

    func updateNSView(_ view: TitleHidingView, context: Context) {}

    final class TitleHidingView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.titleVisibility = .hidden
        }
    }
}
