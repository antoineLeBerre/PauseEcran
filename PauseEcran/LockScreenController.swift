import AppKit
import SwiftUI

/// Recouvre tous les écrans d'une fenêtre plein écran et bloque le Dock,
/// la barre des menus, le changement d'app et l'arrêt forcé pendant la pause.
@MainActor
final class LockScreenController {
    private var fenetres: [NSWindow] = []
    private var optionsPrecedentes: NSApplication.PresentationOptions = []

    func verrouiller(debut: Date, fin: Date, passer: @escaping () -> Void) {
        guard fenetres.isEmpty else { return }

        NSApp.activate()
        optionsPrecedentes = NSApp.presentationOptions
        // Combinaison valide : disableProcessSwitching et hideMenuBar exigent hideDock.
        NSApp.presentationOptions = [
            .hideDock,
            .hideMenuBar,
            .disableProcessSwitching,
            .disableForceQuit,
            .disableSessionTermination,
            .disableHideApplication,
            .disableAppleMenu
        ]

        for ecran in NSScreen.screens {
            let fenetre = FenetreVerrou(
                contentRect: ecran.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            fenetre.setFrame(ecran.frame, display: true)
            // Au-dessus de toutes les autres fenêtres, sur tous les bureaux
            fenetre.level = .screenSaver
            fenetre.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            fenetre.isReleasedWhenClosed = false
            fenetre.backgroundColor = .black
            fenetre.contentView = NSHostingView(rootView: PauseView(debut: debut, fin: fin, passer: passer))
            fenetre.makeKeyAndOrderFront(nil)
            fenetres.append(fenetre)
        }
    }

    func deverrouiller() {
        guard !fenetres.isEmpty else { return }
        fenetres.forEach { $0.orderOut(nil) }
        fenetres.removeAll()
        NSApp.presentationOptions = optionsPrecedentes
    }
}

/// Une fenêtre sans bordure ne peut normalement pas recevoir le clavier ;
/// on l'autorise pour capter les frappes et empêcher qu'elles aillent ailleurs.
private final class FenetreVerrou: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
