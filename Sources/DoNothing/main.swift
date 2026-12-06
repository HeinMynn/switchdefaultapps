import AppKit

@MainActor
final class DoNothingDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Quit even when the helper is opened directly and receives no URL.
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(5)) {
            NSApplication.shared.terminate(nil)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        application.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = DoNothingDelegate()
app.delegate = delegate
app.setActivationPolicy(.prohibited)
withExtendedLifetime(delegate) {
    app.run()
}
