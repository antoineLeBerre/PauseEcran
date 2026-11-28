import SwiftUI

/// Jauge circulaire qui se vide au fil du temps, avec le temps restant au centre.
struct CountdownRing: View {
    let debut: Date
    let fin: Date
    var couleur: Color = .accentColor

    private let lineWidth: CGFloat = 16

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1)) { contexte in
            let restant = max(0, fin.timeIntervalSince(contexte.date))
            let total = max(1, fin.timeIntervalSince(debut))

            GeometryReader { geometry in
                let size = min(geometry.size.width, geometry.size.height)

                ZStack {
                    Circle()
                        .stroke(.quaternary, lineWidth: lineWidth)

                    Circle()
                        .trim(from: 0, to: restant / total)
                        .stroke(couleur, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))

                    Text(Self.formater(restant))
                        .font(.system(size: size * 0.18, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                .padding(lineWidth / 2)
                .frame(width: size, height: size)
            }
            .aspectRatio(1, contentMode: .fit)
        }
    }

    /// Affiche « mm:ss », ou « h:mm:ss » au-delà d'une heure.
    /// Arrondi à la seconde supérieure pour n'afficher 0 qu'à la toute fin.
    static func formater(_ secondes: TimeInterval) -> String {
        let duree = Duration.seconds(Int(secondes.rounded(.up)))
        return secondes >= 3600
            ? duree.formatted(.time(pattern: .hourMinuteSecond))
            : duree.formatted(.time(pattern: .minuteSecond))
    }
}

#Preview {
    CountdownRing(debut: .now, fin: .now.addingTimeInterval(25 * 60))
        .frame(width: 260, height: 260)
        .padding()
}
