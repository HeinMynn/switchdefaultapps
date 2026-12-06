import AppKit

@MainActor
enum DoNothingHandler {
    struct Previous: Codable {
        let path: String
        let bundleID: String?
        let name: String

        init(application: URL) {
            path = application.path
            bundleID = Bundle(url: application)?.bundleIdentifier
            name = application.applicationName
        }

        func resolve() -> URL? {
            let original = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: path),
               bundleID == nil || Bundle(url: original)?.bundleIdentifier == bundleID {
                return original
            }
            return bundleID.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
        }
    }

    private enum Failure: LocalizedError {
        case defaultChanged
        case missingHelper
        case missingPrevious(String)
        case unverified

        var errorDescription: String? {
            switch self {
            case .defaultChanged:
                "The default changed in macOS. Review the current app before switching again."
            case .missingHelper:
                "The Do Nothing helper could not be found in the app bundle."
            case .missingPrevious(let name):
                "Could not find \(name). Choose another app above to open these links again."
            case .unverified:
                "macOS has yet to report the requested default. Refresh to check again."
            }
        }
    }

    private static let bundleID = "local.switchdefaultapps.do-nothing"

    private static var helper: URL {
        Bundle.main.bundleURL.appending(path: "Contents/Helpers/Do Nothing.app")
    }

    static var isAvailable: Bool {
        isHelper(helper)
    }

    static func isHelper(_ application: URL?) -> Bool {
        guard let application else { return false }
        return Bundle(url: application)?.bundleIdentifier == bundleID
    }

    static func enable(
        for item: Association,
        replacing previous: URL,
        beforeAssignment: () -> Void
    ) async throws {
        let expected = canonical(previous)
        guard canonical(item.defaultApplication) == expected else { throw Failure.defaultChanged }
        guard isAvailable else { throw Failure.missingHelper }

        // Launch the packaged helper if needed so Launch Services registers this copy.
        let registered = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        if canonical(registered) != canonical(helper) {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.addsToRecentItems = false
            _ = try await NSWorkspace.shared.openApplication(at: helper, configuration: configuration)
        }

        guard canonical(item.defaultApplication) == expected else { throw Failure.defaultChanged }
        beforeAssignment()
        try await item.setDefault(to: helper)
        guard isHelper(item.defaultApplication) else { throw Failure.unverified }
    }

    static func restore(_ previous: Previous, for item: Association) async throws -> URL {
        guard let application = previous.resolve() else { throw Failure.missingPrevious(previous.name) }
        guard isHelper(item.defaultApplication) else { throw Failure.defaultChanged }
        try await item.setDefault(to: application)
        guard canonical(item.defaultApplication) == canonical(application) else { throw Failure.unverified }
        return application
    }

    private static func canonical(_ url: URL?) -> URL? {
        url?.resolvingSymlinksInPath().standardizedFileURL
    }
}
