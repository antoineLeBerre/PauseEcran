import SwiftUI

@main struct PauseEcranApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("PauseEcran") {
            ContentView()
                .environment(appDelegate.session)
        }
        .windowResizability(.contentSize)
    }
}

/// Garde la session en vie même si la fenêtre est fermée,
/// et empêche de quitter l'app (Cmd‑Q) pendant la pause.
final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor let session = SessionController()

    @MainActor
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        session.estEnPause ? .terminateCancel : .terminateNow
    }
}
