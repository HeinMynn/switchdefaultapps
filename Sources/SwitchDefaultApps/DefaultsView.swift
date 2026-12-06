import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct DefaultsView: View {
    private struct SearchRequest: Equatable {
        let query: String
        let isIndexing: Bool
    }

    private struct DoNothingConfirmation: Identifiable {
        let item: Association
        let previous: URL

        var id: Association { item }
    }

    private enum Browser {
        case apps
        case schemes
        case internet
        case fileTypes
    }

    private struct Change {
        let association: Association
        let previous: URL
        let applied: URL
    }

    private static let common: [Association] = [.scheme("https"), .scheme("http"), .scheme("mailto")]

    @Environment(\.controlActiveState) private var activeState
    @FocusState private var searchFocused: Bool
    @AppStorage("doNothingPreviousHandlers") private var previousHandlersData = Data()
    @AppStorage("customSchemes") private var customSchemeNames = ""
    @AppStorage("recentAssociations") private var recentKeys = ""
    @State private var search = ""
    @State private var index: [AssociationSearch.App] = []
    @State private var isIndexing = true
    @State private var results: [AssociationSearch.Result] = []
    @State private var completedRequest: SearchRequest?
    @State private var submittedQuery: String?
    @State private var browser: Browser?
    @State private var schemes: [AssociationSearch.Result] = []
    @State private var fileTypes: [FileTypeCatalog.Entry] = []
    @State private var internetCategory = InternetCategory.email
    @State private var webProtocol = InternetWebProtocol.https
    @State private var catalogSearch = ""
    @State private var catalogSelection: URL?
    @State private var association: Association?
    @State private var selection: URL?
    @State private var defaultApplication: URL?
    @State private var defaultIsDoNothing = false
    @State private var doNothingConfirmation: DoNothingConfirmation?
    @State private var applications: [URL] = []
    @State private var isApplying = false
    @State private var status = ""
    @State private var latestChange: Change?
    @State private var overviewRevision = 0

    private var searchRequest: SearchRequest {
        SearchRequest(query: search.trimmingCharacters(in: .whitespacesAndNewlines), isIndexing: isIndexing)
    }

    private var browsableSchemes: [AssociationSearch.Result] {
        let installed = Set(schemes.map(\.id))
        let custom = customSchemeNames.split(separator: "\n")
            .compactMap { Association(scheme: String($0)) }
            .filter { !installed.contains($0) }
            .map { AssociationSearch.Result(association: $0, appNames: []) }
        return (schemes + custom).sorted {
            $0.id.identifier.localizedStandardCompare($1.id.identifier) == .orderedAscending
        }
    }

    private func addScheme(_ item: Association) {
        if !browsableSchemes.contains(where: { $0.id == item }) {
            let names = customSchemeNames.split(separator: "\n").map(String.init)
            customSchemeNames = (names + [item.identifier]).joined(separator: "\n")
        }
        show(item)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                header
                Divider()
                workspace
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 820, minHeight: 540)
        .tint(WorkspaceStyle.accent)
        .disabled(isApplying)
        .sheet(item: $doNothingConfirmation) { confirmation in
            doNothingSheet(confirmation)
        }
        .task {
            let catalog = await Task.detached(priority: .userInitiated) { [common = Self.common] in
                let apps = AssociationSearch.index()
                return (
                    apps: apps,
                    schemes: AssociationSearch.schemes(in: apps, including: common),
                    fileTypes: FileTypeCatalog.build(from: apps)
                )
            }.value
            index = catalog.apps
            schemes = catalog.schemes
            fileTypes = catalog.fileTypes
            isIndexing = false
        }
        .task(id: searchRequest) { [request = searchRequest] in
            await updateResults(for: request)
        }
        .onChange(of: activeState) {
            if activeState == .key, !isApplying {
                reload(preserveSelection: true)
                overviewRevision += 1
            }
        }
    }

    @ViewBuilder private var workspace: some View {
        if browser == .internet {
            internetWorkspace
        } else if browser == .fileTypes {
            fileTypeWorkspace
        } else if browser == .schemes {
            HSplitView {
                SchemeBrowser(
                    schemes: browsableSchemes,
                    isLoading: isIndexing,
                    selection: Binding(
                        get: { association },
                        set: { item in
                            if let item { show(item) } else { association = nil }
                        }
                    ),
                    add: addScheme
                )
                .frame(minWidth: 205, idealWidth: 230, maxWidth: 290)

                if let association {
                    handlerDetail(for: association)
                        .frame(minWidth: 380)
                        .layoutPriority(1)
                } else {
                    ContentUnavailableView {
                        Label("Choose a URL scheme", systemImage: "link")
                    } description: {
                        Text("See the current default and other apps that can open it.")
                    }
                    .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
                    .layoutPriority(1)
                }
            }
        } else if let association {
            handlerDetail(for: association)
        } else if browser == .apps {
            Form {
                ApplicationsView(
                    search: $catalogSearch,
                    selectedApplication: $catalogSelection,
                    edit: show
                )
            }
            .formStyle(.grouped)
        } else {
            overview
        }
    }

    private var fileTypeWorkspace: some View {
        HSplitView {
            FileTypeBrowser(
                entries: fileTypes,
                isLoading: isIndexing,
                selection: Binding(
                    get: { association },
                    set: { item in
                        if let item { show(item) } else { association = nil }
                    }
                )
            )
            .frame(minWidth: 230, idealWidth: 250, maxWidth: 330)

            if let association {
                handlerDetail(for: association)
                    .frame(minWidth: 370)
                    .layoutPriority(1)
            } else {
                ContentUnavailableView {
                    Label("Choose a file type", systemImage: "doc")
                } description: {
                    Text("See which app opens that type and choose a different default.")
                }
                .frame(minWidth: 370, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
            }
        }
    }

    private var internetWorkspace: some View {
        HSplitView {
            InternetCategories(selection: Binding(
                get: { internetCategory },
                set: { category in
                    internetCategory = category
                    show(category.association(webProtocol: webProtocol))
                }
            ))
            .frame(minWidth: 205, idealWidth: 225, maxWidth: 275)

            VStack(spacing: 0) {
                if internetCategory == .web {
                    HStack {
                        Picker("Web links", selection: Binding(
                            get: { webProtocol },
                            set: { value in
                                webProtocol = value
                                show(internetCategory.association(webProtocol: value))
                            }
                        )) {
                            ForEach(InternetWebProtocol.allCases, id: \.self) { value in
                                Text(value.rawValue.uppercased()).tag(value)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 220)
                        Spacer()
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .background(WorkspaceStyle.canvas)
                }
                if let association {
                    handlerDetail(for: association)
                }
            }
            .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
            .layoutPriority(1)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            navigationButton("Overview", icon: "square.grid.2x2", selected: browser == nil) {
                search = ""
                association = nil
                browser = nil
                submittedQuery = nil
                searchFocused = false
            }
            navigationButton("Internet", icon: "network", selected: browser == .internet) {
                browse(.internet)
            }
            navigationButton("URL Schemes", icon: "link", selected: browser == .schemes) {
                browse(.schemes)
            }
            navigationButton("File Types", icon: "doc.on.doc", selected: browser == .fileTypes) {
                browse(.fileTypes)
            }
            navigationButton("Applications", icon: "square.stack", selected: browser == .apps) {
                browse(.apps)
            }

            Spacer()

            Button(action: chooseFile) {
                Label("Choose File…", systemImage: "doc.badge.plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("o", modifiers: .command)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 17)
        .frame(width: 176)
        .background(.regularMaterial)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation")
    }

    private func navigationButton(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? WorkspaceStyle.accent : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .background(selected ? WorkspaceStyle.accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var searchInput: Binding<String> {
        Binding(get: { search }, set: setSearch)
    }

    private func setSearch(_ value: String) {
        search = value
        association = nil
        browser = nil
        submittedQuery = nil
    }

    private var header: some View {
        HStack(spacing: 10) {
            if association != nil, browser == nil || browser == .apps {
                Button {
                    association = nil
                    overviewRevision += 1
                } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel("Back")
                .keyboardShortcut(.leftArrow, modifiers: .command)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search apps, file types, or links", text: searchInput)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onKeyPress(.escape) {
                        guard !search.isEmpty else { return .ignored }
                        setSearch("")
                        return .handled
                    }
                    .onSubmit {
                        let request = searchRequest
                        if completedRequest == request, !request.isIndexing {
                            if let result = results.first { show(result.association) }
                        } else {
                            submittedQuery = request.query
                        }
                    }
                if !search.isEmpty {
                    Button {
                        setSearch("")
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
                Button("⌘F") { searchFocused = true }
                    .buttonStyle(.plain)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .keyboardShortcut("f", modifiers: .command)
                    .accessibilityLabel("Focus search")
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(WorkspaceStyle.surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(searchFocused ? WorkspaceStyle.accent.opacity(0.7) : WorkspaceStyle.border)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 13)
        .background(WorkspaceStyle.canvas)
    }

    private var overview: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                if searchRequest.query.isEmpty {
                    overviewHeading

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Common Defaults").font(.headline)
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(Self.common, id: \.self) { item in
                                associationRow(item, compact: true)
                            }
                        }
                    }

                    let recent = recentKeys.split(separator: "\n")
                        .compactMap { Association(storageKey: String($0)) }
                        .filter { !Self.common.contains($0) }
                    if !recent.isEmpty {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            Text("Recently Managed").font(.headline)
                            ForEach(recent, id: \.self) { associationRow($0) }
                        }
                    }
                } else {
                    Text("Search Results").font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    if completedRequest == searchRequest {
                        if results.isEmpty, !isIndexing {
                            ContentUnavailableView.search(text: searchRequest.query)
                        }
                        LazyVStack(spacing: 8) {
                            ForEach(results) { result in
                                associationRow(result.association, appNames: result.appNames)
                            }
                        }
                    }
                    if isIndexing { ProgressView("Finding installed apps…") }
                }
            }
            .padding(24)
        }
        .background(WorkspaceStyle.canvas)
    }

    private var overviewHeading: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("What do you want to open?")
                    .font(.system(size: 30, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Search for an app, file extension, or link.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(WorkspaceStyle.accent)
                .frame(width: 62, height: 62)
                .background(WorkspaceStyle.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 17))
                .accessibilityHidden(true)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(.linearGradient(colors: [WorkspaceStyle.accent.opacity(0.10), WorkspaceStyle.surface],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(WorkspaceStyle.border)
                .allowsHitTesting(false)
        }
    }

    private func associationRow(_ item: Association, appNames: [String] = [], compact: Bool = false) -> some View {
        AssociationRow(item: item, appNames: appNames, revision: overviewRevision, compact: compact) {
            show(item)
        }
    }

    private func handlerDetail(for item: Association) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        WorkspaceIcon(symbol: item.symbol, size: 46)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                            Text(item.detail).font(.caption.monospaced()).foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.bottom, 12)

                    Text("Open With").font(.headline)
                    if applications.isEmpty {
                        Text("macOS found no compatible applications.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .workspaceCard()
                    }
                    let labels = applicationPickerLabels(for: applications)
                    ForEach(applications, id: \.self) { app in
                        handlerRow(app, showPath: labels[app] != app.applicationName)
                    }
                    doNothingSection(for: item)
                }
                .padding(22)
            }

            Divider()
            handlerActions(for: item)
        }
        .background(WorkspaceStyle.canvas)
    }

    private func handlerRow(_ app: URL, showPath: Bool) -> some View {
        let selected = selection == app
        return Button {
            selection = app
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                    .resizable()
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(app.applicationName).font(.system(size: 13, weight: .medium))
                    if showPath {
                        Text(app.path).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: 6)
                if app == defaultApplication {
                    Text("Current Default")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(WorkspaceStyle.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(WorkspaceStyle.accent.opacity(0.10), in: Capsule())
                }
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? WorkspaceStyle.accent : Color.secondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .workspaceCard(selected: selected)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(app.path)
    }

    private func handlerActions(for item: Association) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            if !status.isEmpty || canUndo(item) {
                HStack(alignment: .firstTextBaseline) {
                    Text(status).foregroundStyle(.secondary)
                    Spacer()
                    if canUndo(item), let change = latestChange {
                        Button("Undo") { undo(change) }
                    }
                }
            }
            HStack {
                Button {
                    reload(preserveSelection: true)
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                Spacer()
                if isApplying { ProgressView().controlSize(.small) }
                let canApply = selection != nil && selection != defaultApplication && !isApplying
                Button {
                    if let selection { apply(selection, to: item) }
                } label: {
                    Text("Set Default")
                        .foregroundStyle(canApply ? WorkspaceStyle.onAccent : Color.secondary)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canApply)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 13)
        .background(.regularMaterial)
    }

    @ViewBuilder private func doNothingSection(for item: Association) -> some View {
        if case .scheme = item {
            if defaultIsDoNothing {
                let previous = previousHandlers[item.identifier]
                HStack(alignment: .center, spacing: 12) {
                    WorkspaceIcon(symbol: "link.badge.plus", size: 34)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Links are ignored").font(.headline)
                        Text(previous == nil
                             ? "Choose an app above to open these links again."
                             : "Do Nothing discards links for this scheme.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let previous {
                        Button("Restore \(previous.name)") { restoreDoNothing(item, previous: previous) }
                    }
                }
                .padding(12)
                .workspaceCard()
            } else if let current = defaultApplication, DoNothingHandler.isAvailable {
                Divider().padding(.vertical, 4)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Ignore links for this scheme").font(.headline)
                        Text("The current app is saved so you can restore it later.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Do Nothing…") {
                        doNothingConfirmation = DoNothingConfirmation(item: item, previous: current)
                    }
                }
                .padding(12)
                .workspaceCard()
            }
        }
    }

    private func doNothingSheet(_ confirmation: DoNothingConfirmation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ignore \(confirmation.item.detail) links?").font(.title3.bold())
            Text("These links will stop opening \(confirmation.previous.applicationName). You can restore this app from the scheme’s settings.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { doNothingConfirmation = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Do Nothing", role: .destructive) {
                    doNothingConfirmation = nil
                    enableDoNothing(confirmation)
                }
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private var previousHandlers: [String: DoNothingHandler.Previous] {
        (try? JSONDecoder().decode([String: DoNothingHandler.Previous].self, from: previousHandlersData)) ?? [:]
    }

    private func savePrevious(_ previous: DoNothingHandler.Previous?, for item: Association) {
        var entries = previousHandlers
        entries[item.identifier] = previous
        if let data = try? JSONEncoder().encode(entries) { previousHandlersData = data }
    }

    private func enableDoNothing(_ confirmation: DoNothingConfirmation) {
        let item = confirmation.item
        let previous = DoNothingHandler.Previous(application: confirmation.previous)
        isApplying = true
        status = ""
        Task {
            defer {
                reload()
                isApplying = false
            }
            do {
                try await DoNothingHandler.enable(for: item, replacing: confirmation.previous) {
                    savePrevious(previous, for: item)
                }
                latestChange = nil
                status = "Links for \(item.detail) will be ignored."
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func restoreDoNothing(_ item: Association, previous: DoNothingHandler.Previous) {
        isApplying = true
        status = ""
        Task {
            defer {
                reload()
                isApplying = false
            }
            do {
                let restored = try await DoNothingHandler.restore(previous, for: item)
                savePrevious(nil, for: item)
                latestChange = nil
                status = "\(restored.applicationName) is the default again."
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func updateResults(for request: SearchRequest) async {
        guard !request.query.isEmpty else { return }
        do {
            try await Task.sleep(for: .milliseconds(100))
        } catch {
            return
        }

        let apps = index
        let matches = await Task.detached(priority: .userInitiated) {
            AssociationSearch.results(for: request.query, in: apps)
        }.value
        guard !Task.isCancelled, searchRequest == request else { return }

        results = matches
        completedRequest = request
        if submittedQuery == request.query, !request.isIndexing, let first = matches.first {
            submittedQuery = nil
            show(first.association)
        }
    }

    private func browse(_ destination: Browser) {
        search = ""
        submittedQuery = nil
        association = nil
        browser = destination
        searchFocused = false
        if destination == .internet {
            show(internetCategory.association(webProtocol: webProtocol))
        }
    }

    private func show(_ item: Association) {
        searchFocused = false
        if case .contentType = item, browser == .schemes || browser == .internet { browser = nil }
        association = item
        submittedQuery = nil
        status = ""
        reload()
        let previous = recentKeys.split(separator: "\n").map(String.init)
        recentKeys = ([item.storageKey] + previous.filter { $0 != item.storageKey })
            .prefix(10).joined(separator: "\n")
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.message = "Choose a file to look up its content type."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType {
            show(.contentType(type))
        } else if let item = Association(fileType: url.pathExtension) {
            show(item)
        }
    }

    private func reload(preserveSelection: Bool = false) {
        guard let association else { return }
        let previousSelection = selection
        let current = association.defaultApplication?.resolvingSymlinksInPath().standardizedFileURL
        defaultApplication = current
        defaultIsDoNothing = DoNothingHandler.isHelper(current)
        var candidates = Set(association.candidates.map { $0.resolvingSymlinksInPath().standardizedFileURL })
        if let current { candidates.insert(current) }
        candidates = candidates.filter { $0 == current || !DoNothingHandler.isHelper($0) }
        applications = candidates.sorted { lhs, rhs in
            if lhs == current { return rhs != current }
            if rhs == current { return false }
            let order = lhs.applicationName.localizedStandardCompare(rhs.applicationName)
            return order == .orderedSame ? lhs.path < rhs.path : order == .orderedAscending
        }
        if preserveSelection, let previousSelection, candidates.contains(previousSelection) {
            selection = previousSelection
        } else {
            selection = current
        }
    }

    private func canUndo(_ item: Association) -> Bool {
        latestChange?.association == item && latestChange?.applied == defaultApplication
    }

    private func undo(_ change: Change) {
        reload()
        guard defaultApplication == change.applied else {
            latestChange = nil
            status = "The default changed in macOS. Review the current app before switching again."
            return
        }
        apply(change.previous, to: change.association, restoring: true)
    }

    private func apply(_ target: URL, to item: Association, restoring: Bool = false) {
        reload(preserveSelection: true)
        guard target != defaultApplication, applications.contains(target) else { return }
        let previous = defaultApplication
        isApplying = true
        status = ""
        Task {
            defer { isApplying = false }
            do {
                try await item.setDefault(to: target)
                reload()
                guard defaultApplication == target else {
                    status = "macOS has yet to report the requested default. Refresh to check again."
                    return
                }
                if DoNothingHandler.isHelper(previous) {
                    savePrevious(nil, for: item)
                    latestChange = nil
                } else if restoring {
                    latestChange = nil
                } else {
                    latestChange = previous.map { Change(association: item, previous: $0, applied: target) }
                }
                status = "\(target.applicationName) is now the default for \(item.detail)."
            } catch {
                reload(preserveSelection: true)
                status = error.localizedDescription
            }
        }
    }
}

private struct AssociationRow: View {
    private struct Lookup: Equatable {
        let item: Association
        let revision: Int
    }

    private enum DefaultLabel {
        case pending
        case resolved(URL?, name: String)
    }

    let item: Association
    let appNames: [String]
    let revision: Int
    let compact: Bool
    let select: () -> Void

    @State private var defaultLabel = DefaultLabel.pending

    var body: some View {
        Button(action: select) {
            Group {
                if compact {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            WorkspaceIcon(symbol: item.symbol, size: 32)
                            Spacer()
                            chevron
                        }
                        Text(item.title).font(.headline).lineLimit(1)
                        currentHandler
                    }
                } else {
                    HStack(spacing: 12) {
                        WorkspaceIcon(symbol: item.symbol, size: 34)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.headline)
                            Text(([item.detail] + appNames).joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 12)
                        currentHandler
                        chevron
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .workspaceCard()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .task(id: Lookup(item: item, revision: revision)) {
            let current = await DefaultApplicationLookup.shared.resolve(item)
            guard !Task.isCancelled, let current else { return }
            defaultLabel = .resolved(current.url, name: current.name)
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var currentHandler: some View {
        if case .resolved(let url, let name) = defaultLabel {
            HStack(spacing: 5) {
                if let url {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable().frame(width: 16, height: 16)
                        .accessibilityHidden(true)
                }
                Text(name)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            }
            .help(url?.path ?? item.detail)
        } else {
            Text("Checking…").foregroundStyle(.tertiary)
        }
    }

}

// Serialize Launch Services requests off the main actor and skip rows that have disappeared.
private actor DefaultApplicationLookup {
    static let shared = DefaultApplicationLookup()

    func resolve(_ association: Association) -> (url: URL?, name: String)? {
        guard !Task.isCancelled else { return nil }
        let current = association.defaultApplication
        return (current, current?.applicationName ?? "No default")
    }
}
