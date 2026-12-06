import Foundation

struct AssociationSearch {
    struct App: Sendable {
        let name: String
        let associations: [Association]
    }

    struct Result: Identifiable, Sendable {
        let association: Association
        let appNames: [String]

        var id: Association { association }
    }

    static func index() -> [App] {
        ApplicationCatalog.installedApplications().map { app in
            App(name: app.applicationName, associations: ApplicationCatalog.associations(for: app))
        }
    }

    static func schemes(in apps: [App], including common: [Association]) -> [Result] {
        var appNames = Dictionary(uniqueKeysWithValues: common.map { ($0, Set<String>()) })
        for app in apps {
            for case .scheme(let scheme) in app.associations {
                appNames[.scheme(scheme), default: []].insert(app.name)
            }
        }
        return appNames.map { Result(association: $0.key, appNames: $0.value.sorted()) }
            .sorted { $0.association.identifier.localizedStandardCompare($1.association.identifier) == .orderedAscending }
    }

    private static func explicitAssociation(for query: String) -> Association? {
        if let colon = query.firstIndex(of: ":"),
           let scheme = Association(scheme: String(query[..<colon])) {
            return scheme
        }

        // A leading dot explicitly requests an extension, including unregistered extensions.
        if query.hasPrefix(".") { return Association(fileType: query) }
        return nil
    }

    static func results(for input: String, in apps: [App]) -> [Result] {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }

        if let association = explicitAssociation(for: query) {
            return [Result(association: association, appNames: [])]
        }

        let matchedApps = apps.filter { $0.name.localizedStandardContains(query) }
        var namesByAssociation: [Association: Set<String>] = [:]
        for app in matchedApps {
            for association in app.associations {
                namesByAssociation[association, default: []].insert(app.name)
            }
        }

        var exact: [Association] = []
        if let type = Association(fileType: query), case .contentType(let contentType) = type,
           !contentType.isDynamic {
            exact.append(type)
        }
        if let scheme = Association(scheme: query),
           apps.contains(where: { $0.associations.contains(scheme) }) || namesByAssociation.isEmpty {
            exact.append(scheme)
        }

        let matches = namesByAssociation.keys.filter { !exact.contains($0) }.sorted { first, second in
            if case .scheme = first, case .contentType = second { return true }
            if case .contentType = first, case .scheme = second { return false }
            let order = first.title.localizedStandardCompare(second.title)
            return order == .orderedSame ? first.identifier < second.identifier : order == .orderedAscending
        }
        return (exact + matches).map { association in
            let names = namesByAssociation[association] ?? []
            return Result(association: association, appNames: names.sorted())
        }
    }
}
