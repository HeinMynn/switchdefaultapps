import SwiftUI

struct FileTypeBrowser: View {
    let entries: [FileTypeCatalog.Entry]
    let isLoading: Bool
    @Binding var selection: Association?
    @State private var filter = ""

    var body: some View {
        let matches = FileTypeCatalog.matching(filter, in: entries)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("File Types")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                TextField("Name, extension, or identifier", text: $filter)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        if let first = matches.first { selection = first.id }
                    }
            }
            .padding(12)
            Divider()

            if isLoading {
                ProgressView("Finding file types…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if matches.isEmpty {
                ContentUnavailableView.search(text: filter)
            } else {
                List(matches, selection: $selection) { entry in
                    HStack(spacing: 8) {
                        WorkspaceIcon(symbol: "doc", size: 29)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.name).lineLimit(1)
                            Text(entry.summary)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 4)
                    .help(entry.type.identifier)
                    .tag(entry.id)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxHeight: .infinity)
        .background(WorkspaceStyle.canvas)
    }
}
