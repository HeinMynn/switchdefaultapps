import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ApplicationCatalog {
    static func installedApplications() -> [URL] {
        let manager = FileManager.default
        let roots = manager.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask, .systemDomainMask])
            + [URL(fileURLWithPath: "/System/Library/CoreServices/Applications", isDirectory: true)]
        var applications = Set<URL>()
        for root in roots {
            guard let contents = manager.enumerator(
                at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
            ) else { continue }
            for case let url as URL in contents {
                guard url.pathExtension.lowercased() == "app",
                      (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
                applications.insert(url.resolvingSymlinksInPath().standardizedFileURL)
                contents.skipDescendants()
            }
        }
        return applications.sorted { first, second in
            let order = first.applicationName.localizedStandardCompare(second.applicationName)
            return order == .orderedSame ? first.path < second.path : order == .orderedAscending
        }
    }

    static func associations(for application: URL) -> [Association] {
        let info = Bundle(url: application)?.infoDictionary ?? [:]
        let urlTypes = info["CFBundleURLTypes"] as? [[String: Any]] ?? []
        let schemes = urlTypes.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
            .compactMap { Association(scheme: $0) }

        let documentTypes = info["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
        let fileTypes = documentTypes.flatMap { documentType -> [UTType] in
            let identifiers = documentType["LSItemContentTypes"] as? [String] ?? []
            if !identifiers.isEmpty { return identifiers.compactMap { UTType($0) } }
            let extensions = documentType["CFBundleTypeExtensions"] as? [String] ?? []
            return extensions.compactMap { UTType(filenameExtension: $0) }
        }

        return sortedUnique(schemes) + sortedUnique(fileTypes.map(Association.contentType))
    }

    private static func sortedUnique(_ associations: [Association]) -> [Association] {
        Set(associations).sorted { $0.identifier.localizedStandardCompare($1.identifier) == .orderedAscending }
    }
}

struct ApplicationsView: View {
    @Binding var search: String
    @Binding var selectedApplication: URL?
    let edit: (Association) -> Void

    @State private var applications: [URL] = []
    @State private var associations: [Association] = []
    @State private var isLoading = true

    private var matchingApplications: [URL] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return applications }
        return applications.filter { app in
            app.applicationName.localizedStandardContains(query)
                || app.path.localizedStandardContains(query)
        }
    }

    var body: some View {
        let matches = matchingApplications
        let labels = applicationPickerLabels(for: matches)
        Group {
            Section("Installed Applications") {
                TextField("Find an app", text: $search, prompt: Text("Telegram, Preview, VLC…"))
                if isLoading {
                    ProgressView("Finding applications…")
                } else if matches.isEmpty {
                    Text("No matching applications.").foregroundStyle(.secondary)
                } else {
                    Picker("Application", selection: $selectedApplication) {
                        Text("Choose an application").tag(nil as URL?)
                        ForEach(matches, id: \.self) { app in
                            Text(labels[app] ?? app.applicationName)
                                .help(app.path)
                                .tag(Optional(app))
                        }
                    }
                }
            }
            .task {
                applications = await Task.detached(priority: .userInitiated) {
                    ApplicationCatalog.installedApplications()
                }.value
                isLoading = false
                updateSelection()
            }
            .onChange(of: search) { updateSelection() }
            .onChange(of: selectedApplication, initial: true) {
                associations = selectedApplication.map(ApplicationCatalog.associations) ?? []
            }
            if let selectedApplication {
                Section("Declared Associations") {
                    LabeledContent("Path", value: selectedApplication.path)
                    if associations.isEmpty {
                        Text("This app declares no URL schemes or file types.").foregroundStyle(.secondary)
                    }
                    ForEach(associations, id: \.self) { association in
                        associationRow(association)
                    }
                }
            }
        }
    }

    private func updateSelection() {
        if let selectedApplication, matchingApplications.contains(selectedApplication) { return }
        selectedApplication = matchingApplications.count == 1 ? matchingApplications.first : nil
    }

    private func associationRow(_ association: Association) -> some View {
        let title = association.title
        let details = association.detail

        return LabeledContent {
            Button("Manage…") { edit(association) }
                .accessibilityLabel("Manage \(title)")
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text(details).font(.caption).foregroundStyle(.secondary)
                Text("Current default: \(association.defaultApplication?.applicationName ?? "None found")")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
