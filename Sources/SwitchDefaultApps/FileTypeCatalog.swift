import Foundation
import UniformTypeIdentifiers

enum FileTypeCatalog {
    struct Entry: Identifiable, Sendable {
        let type: UTType
        let name: String
        let extensions: [String]

        var id: Association { .contentType(type) }

        var summary: String {
            extensions.isEmpty ? type.identifier : extensions.map { ".\($0)" }.joined(separator: ", ")
        }
    }

    static func build(from apps: [AssociationSearch.App]) -> [Entry] {
        let types = Set(apps.flatMap { app in
            app.associations.compactMap { association -> UTType? in
                guard case .contentType(let type) = association else { return nil }
                return type
            }
        })
        return types.map { type in
            let extensions = Set(type.tags[.filenameExtension] ?? [])
            return Entry(
                type: type,
                name: type.localizedDescription ?? type.identifier,
                extensions: extensions.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            )
        }
        .sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.type.identifier < $1.type.identifier : order == .orderedAscending
        }
    }

    static func matching(_ input: String, in entries: [Entry]) -> [Entry] {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return entries }
        let extensionOnly = query.hasPrefix(".")
        let extensionQuery = extensionOnly ? String(query.dropFirst()) : query
        var exact: [Entry] = []
        var partial: [Entry] = []
        for entry in entries {
            if entry.extensions.contains(where: { $0.caseInsensitiveCompare(extensionQuery) == .orderedSame })
                || (!extensionOnly && entry.type.identifier.caseInsensitiveCompare(query) == .orderedSame) {
                exact.append(entry)
            } else if (extensionQuery.isEmpty && !entry.extensions.isEmpty)
                || entry.extensions.contains(where: { $0.localizedStandardContains(extensionQuery) })
                || (!extensionOnly && (
                    entry.name.localizedStandardContains(query)
                        || entry.type.identifier.localizedStandardContains(query)
                )) {
                partial.append(entry)
            }
        }
        return exact + partial
    }
}
