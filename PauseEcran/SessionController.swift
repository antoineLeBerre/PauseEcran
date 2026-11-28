import SwiftUI

/// Gère l'enchaînement d'une session : temps d'utilisation, puis pause
/// pendant laquelle le Mac est verrouillé.
@MainActor @Observable
final class SessionController {
    enum Phase: Equatable {
        case configuration
        case utilisation(debut: Date, fin: Date)
        case pause(debut: Date, fin: Date)
    }

    private(set) var phase: Phase = .configuration

    var estEnPause: Bool {
        if case .pause = phase { return true }
        return false
    }

    private var tache: Task<Void, Never>?
    private let verrou = LockScreenController()
    private let annonceur = Annonceur()
    private let son = SonController()

    /// Minutes restantes auxquelles une annonce vocale est faite, de la plus grande à la plus petite.
    private let annonces = [30, 15, 10, 5]

    /// Lance le minuteur d'utilisation ; la pause démarre automatiquement à la fin.
    func demarrer(minutesUtilisation: Int, minutesPause: Int) {
        tache?.cancel()
        let debut = Date.now
        let fin = debut.addingTimeInterval(TimeInterval(minutesUtilisation * 60))
        phase = .utilisation(debut: debut, fin: fin)
        son.demanderAutorisation()

        tache = Task {
            // On ignore les annonces qui tomberaient au démarrage ou avant
            // (ex. « Il reste 30 minutes » pour une session de 30 minutes).
            for minutes in annonces where minutes < minutesUtilisation {
                let moment = fin.addingTimeInterval(TimeInterval(-minutes * 60))
                guard await attendre(jusqua: moment) else { return }
                annonceur.annoncerTempsRestant(minutes: minutes)
            }

            guard await attendre(jusqua: fin) else { return }
            await lancerPause(minutes: minutesPause)
        }
    }

    /// Arrête la session en cours et revient aux réglages.
    func arreter() {
        tache?.cancel()
        tache = nil
        verrou.deverrouiller()
        son.retablir()
        phase = .configuration
    }

    private func lancerPause(minutes: Int) async {
        let debut = Date.now
        let fin = debut.addingTimeInterval(TimeInterval(minutes * 60))
        phase = .pause(debut: debut, fin: fin)
        son.couper()
        verrou.verrouiller(debut: debut, fin: fin) { [weak self] in
            self?.arreter()
        }

        guard await attendre(jusqua: fin) else { return }
        arreter()
    }

    /// Attend jusqu'à la date donnée ; renvoie `false` si la tâche a été annulée.
    private func attendre(jusqua date: Date) async -> Bool {
        do {
            try await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow)))
            return true
        } catch {
            return false
        }
    }
}
