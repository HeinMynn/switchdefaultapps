import SwiftUI

struct SchemeBrowser: View {
    let schemes: [AssociationSearch.Result]
    let isLoading: Bool
    @Binding var selection: Association?
    let add: (Association) -> Void
    @State private var filter = ""
    @State private var isAdding = false
    @State private var input = ""

    private var newScheme: Association? { Association(schemeOrLink: input) }

    private var matches: [AssociationSearch.Result] {
        let query = filter.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return schemes }
        return schemes.filter { result in
            result.association.detail.localizedStandardContains(query)
                || result.appNames.contains { $0.localizedStandardContains(query) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("URL Schemes").font(.headline)
                    Spacer()
                    Button("Add Scheme…") {
                        input = ""
                        isAdding = true
                    }
                }
                TextField("Filter by scheme or app", text: $filter)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(12)
            Divider()

            if isLoading {
                ProgressView("Finding URL schemes…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if matches.isEmpty {
                ContentUnavailableView.search(text: filter)
            } else {
                List(matches, selection: $selection) { result in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(result.association.detail)
                        if !result.appNames.isEmpty {
                            Text(result.appNames.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .tag(result.association)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxHeight: .infinity)
        .background(WorkspaceStyle.canvas)
        .sheet(isPresented: $isAdding) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Add URL Scheme").font(.headline)
                TextField("Scheme or link", text: $input, prompt: Text("tg or tg://"))
                    .textFieldStyle(.roundedBorder)
                Text("The scheme is saved to this list. Its macOS default stays as it is.")
                    .foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button("Cancel", role: .cancel) { isAdding = false }
                        .keyboardShortcut(.cancelAction)
                    Button("Add") {
                        guard let newScheme else { return }
                        filter = ""
                        add(newScheme)
                        isAdding = false
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(newScheme == nil)
                }
            }
            .padding(20)
            .frame(width: 365)
        }
    }
}
