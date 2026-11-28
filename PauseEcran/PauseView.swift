import SwiftUI

/// Écran affiché en plein écran pendant la pause, quand le Mac est verrouillé.
struct PauseView: View {
    let debut: Date
    let fin: Date
    let passer: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 32) {
                Text("C'est l'heure de la pause")
                    .font(.largeTitle.bold())

                CountdownRing(debut: debut, fin: fin, couleur: .green)
                    .frame(width: 320, height: 320)

                Text("Ton Mac sera de nouveau utilisable à la fin du minuteur.")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                #if DEBUG
                // Sortie de secours pendant le développement uniquement
                Button("Passer la pause (debug)", action: passer)
                    .buttonStyle(.bordered)
                #endif
            }
            .foregroundStyle(.white)
        }
        .environment(\.colorScheme, .dark)
    }
}

#Preview {
    PauseView(debut: .now, fin: .now.addingTimeInterval(60 * 60), passer: {})
        .frame(width: 900, height: 600)
}
