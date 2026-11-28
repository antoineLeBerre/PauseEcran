import AVFoundation

/// Annonce vocalement le temps restant (« Il reste 15 minutes »).
@MainActor
final class Annonceur {
    private let synthetiseur = AVSpeechSynthesizer()
    private let voix = AVSpeechSynthesisVoice(language: "fr-FR")

    func annoncerTempsRestant(minutes: Int) {
        let enonce = AVSpeechUtterance(string: "Il reste \(minutes) minutes")
        enonce.voice = voix
        synthetiseur.speak(enonce)
    }
}
