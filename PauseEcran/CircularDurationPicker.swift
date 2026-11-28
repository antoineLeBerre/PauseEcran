import SwiftUI

/// Sélecteur de durée circulaire, inspiré de Forest : on fait glisser la
/// poignée autour du cercle pour choisir le nombre de minutes.
/// Le cercle part de `minimum` (à midi) et un tour complet atteint `maximum`.
struct CircularDurationPicker: View {
    @Binding var minutes: Int
    var minimum: Int
    var maximum: Int
    var step: Int

    private let lineWidth: CGFloat = 14
    private let knobSize: CGFloat = 28

    /// Proportion du cercle remplie (0...1) : 0 au minimum, 1 au maximum.
    private var fraction: Double {
        guard maximum > minimum else { return 0 }
        let value = Double(minutes - minimum) / Double(maximum - minimum)
        return min(max(value, 0), 1)
    }

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let radius = (size - knobSize) / 2

            ZStack {
                // Piste de fond
                Circle()
                    .stroke(.quaternary, lineWidth: lineWidth)

                // Partie remplie, de midi jusqu'à la poignée
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                // Durée affichée au centre
                VStack(spacing: 2) {
                    Text("\(minutes)")
                        .font(.system(size: size * 0.22, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(minutes)))
                    Text("minutes")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                // Poignée
                Circle()
                    .fill(.white)
                    .shadow(radius: 2)
                    .frame(width: knobSize, height: knobSize)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(fraction * 360))
            }
            .padding(knobSize / 2)
            .frame(width: size, height: size)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        updateMinutes(at: value.location, center: CGPoint(x: size / 2, y: size / 2))
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Durée")
        .accessibilityValue("\(minutes) minutes")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: minutes = min(minutes + step, maximum)
            case .decrement: minutes = max(minutes - step, minimum)
            @unknown default: break
            }
        }
    }

    /// Convertit la position du curseur en durée, arrondie au pas le plus proche.
    private func updateMinutes(at location: CGPoint, center: CGPoint) {
        // Angle mesuré depuis midi, dans le sens horaire (0...360)
        let dx = location.x - center.x
        let dy = location.y - center.y
        var degrees = atan2(dx, -dy) * 180 / .pi
        if degrees < 0 { degrees += 360 }

        let newFraction = degrees / 360

        // Empêche de passer directement du maximum au minimum (et inversement)
        // en franchissant midi : on reste bloqué en butée.
        if fraction > 0.75 && newFraction < 0.25 {
            minutes = maximum
            return
        }
        if fraction < 0.25 && newFraction > 0.75 {
            minutes = minimum
            return
        }

        // Les pas sont comptés à partir du minimum
        let raw = newFraction * Double(maximum - minimum)
        let stepped = minimum + Int((raw / Double(step)).rounded()) * step
        let clamped = min(max(stepped, minimum), maximum)
        if clamped != minutes {
            withAnimation(.snappy(duration: 0.15)) {
                minutes = clamped
            }
        }
    }
}

#Preview {
    @Previewable @State var minutes = 75
    CircularDurationPicker(minutes: $minutes, minimum: 60, maximum: 120, step: 1)
        .frame(width: 260, height: 260)
        .padding()
}
