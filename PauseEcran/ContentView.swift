import SwiftUI

/// Affiche les réglages, ou le minuteur quand une session est en cours.
struct ContentView: View {
    @Environment(SessionController.self) private var session

    var body: some View {
        switch session.phase {
        case .configuration:
            ConfigurationView()
        case let .utilisation(debut, fin), let .pause(debut, fin):
            MinuteurView(debut: debut, fin: fin)
        }
    }
}

/// Panneau de réglages : durée d'utilisation du Mac, puis durée de la pause
/// pendant laquelle le Mac ne pourra plus être utilisé.
private struct ConfigurationView: View {
    @Environment(SessionController.self) private var session

    /// Durée (en minutes) pendant laquelle on peut utiliser le Mac librement.
    @AppStorage("dureeUtilisation") private var dureeUtilisation = 50
    /// Durée (en minutes) pendant laquelle le Mac est bloqué.
    @AppStorage("dureePause") private var dureePause = 61

    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 16) {
                DurationButton(
                    titre: "Temps d'utilisation",
                    symbole: "laptopcomputer",
                    minutes: $dureeUtilisation,
                    minimum: 1,
                    maximum: 240,
                    step: 1
                )
                DurationButton(
                    titre: "Temps de pause",
                    symbole: "cup.and.saucer",
                    minutes: $dureePause,
                    minimum: 1,
                    maximum: 120,
                    step: 1
                )
            }

            Button {
                session.demarrer(minutesUtilisation: dureeUtilisation, minutesPause: dureePause)
            } label: {
                Text("Démarrer")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(24)
        .frame(width: 368)
    }
}

/// Page du minuteur : la jauge se vide jusqu'au début de la pause.
private struct MinuteurView: View {
    @Environment(SessionController.self) private var session
    let debut: Date
    let fin: Date

    var body: some View {
        VStack(spacing: 24) {
            Text("Temps d'utilisation restant")
                .font(.headline)

            CountdownRing(debut: debut, fin: fin)
                .frame(width: 260, height: 260)

            Button("Arrêter", role: .cancel) {
                session.arreter()
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 368)
    }
}

/// Bouton affichant une durée ; un clic ouvre une pop-in avec le sélecteur circulaire.
private struct DurationButton: View {
    let titre: String
    let symbole: String
    @Binding var minutes: Int
    let minimum: Int
    let maximum: Int
    let step: Int

    @State private var afficherSelecteur = false

    var body: some View {
        Button {
            afficherSelecteur = true
        } label: {
            VStack(spacing: 8) {
                Image(systemName: symbole)
                    .font(.title)
                Text(titre)
                    .font(.headline)
                Text("\(minutes) min")
                    .font(.title2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(width: 160, height: 120)
        }
        .buttonStyle(.bordered)
        .onAppear {
            // Ramène une valeur enregistrée hors limites dans la plage autorisée
            minutes = min(max(minutes, minimum), maximum)
        }
        .popover(isPresented: $afficherSelecteur, arrowEdge: .bottom) {
            VStack(spacing: 16) {
                Text(titre)
                    .font(.headline)
                CircularDurationPicker(minutes: $minutes, minimum: minimum, maximum: maximum, step: step)
                    .frame(width: 240, height: 240)
            }
            .padding(20)
        }
    }
}

#Preview {
    ContentView()
        .environment(SessionController())
}
