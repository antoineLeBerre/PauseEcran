import AudioToolbox
import CoreAudio
import Foundation

/// Coupe le son du Mac pendant la pause puis le rétablit.
///
/// Méthode principale : un « tap » Core Audio global en mode muet, qui
/// réduit au silence toutes les apps quelle que soit la sortie (y compris
/// un écran DisplayPort/HDMI dont le volume ne se règle pas).
/// Nécessite l'autorisation « Enregistrement audio du système » ; si elle
/// est refusée, on se rabat sur la sourdine de la sortie audio par défaut.
@MainActor
final class SonController {
    /// Ce qu'il faut défaire pour rétablir le son.
    private enum EtatPrecedent {
        case tap(TapSilencieux)
        case muet(AudioDeviceID, UInt32)
        case volume(AudioDeviceID, Float32)
    }

    private var etatPrecedent: EtatPrecedent?

    /// Démarre brièvement un tap (sans couper le son) pour que macOS demande
    /// l'autorisation maintenant, et non pendant la pause où l'écran est masqué.
    func demanderAutorisation() {
        guard etatPrecedent == nil else { return }
        TapSilencieux(muet: false)?.arreter()
    }

    func couper() {
        guard etatPrecedent == nil else { return }

        if let tap = TapSilencieux(muet: true) {
            etatPrecedent = .tap(tap)
            return
        }

        // Repli : sourdine de la sortie, ou volume à 0 si la sourdine n'existe pas.
        guard let sortie = CoreAudio.sortieParDefaut() else { return }
        if let muet = CoreAudio.lire(sortie, CoreAudio.adresseMuet, defaut: UInt32(0)),
           CoreAudio.ecrire(sortie, CoreAudio.adresseMuet, UInt32(1)) {
            etatPrecedent = .muet(sortie, muet)
        } else if let volume = CoreAudio.lire(sortie, CoreAudio.adresseVolume, defaut: Float32(0)),
                  CoreAudio.ecrire(sortie, CoreAudio.adresseVolume, Float32(0)) {
            etatPrecedent = .volume(sortie, volume)
        }
    }

    func retablir() {
        switch etatPrecedent {
        case let .tap(tap):
            tap.arreter()
        case let .muet(sortie, muet):
            _ = CoreAudio.ecrire(sortie, CoreAudio.adresseMuet, muet)
        case let .volume(sortie, volume):
            _ = CoreAudio.ecrire(sortie, CoreAudio.adresseVolume, volume)
        case nil:
            break
        }
        etatPrecedent = nil
    }
}

/// Tap global sur toutes les apps, branché sur un périphérique agrégé privé.
/// Le tap doit être lu en continu pour que la coupure s'applique : un IOProc
/// vide s'en charge.
private final class TapSilencieux {
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var agregatID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?

    init?(muet: Bool) {
        guard let sortie = CoreAudio.sortieParDefaut(),
              let uidSortie = CoreAudio.uid(de: sortie) else { return nil }

        // Toutes les apps, aucune exclusion
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.name = "PauseEcran"
        description.isPrivate = true
        description.muteBehavior = muet ? .muted : .unmuted
        guard AudioHardwareCreateProcessTap(description, &tapID) == noErr else { return nil }

        let configuration: [String: Any] = [
            kAudioAggregateDeviceNameKey: "PauseEcran",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceMainSubDeviceKey: uidSortie,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uidSortie]],
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true
            ]]
        ]
        guard AudioHardwareCreateAggregateDevice(configuration as CFDictionary, &agregatID) == noErr,
              let procID = Self.creerIOProcVide(agregatID) else {
            arreter()
            return nil
        }
        ioProcID = procID

        guard AudioDeviceStart(agregatID, procID) == noErr else {
            arreter()
            return nil
        }
    }

    /// Le bloc est appelé sur un thread audio : il ne doit pas hériter du MainActor.
    private nonisolated static func creerIOProcVide(_ appareil: AudioObjectID) -> AudioDeviceIOProcID? {
        var procID: AudioDeviceIOProcID?
        let statut = AudioDeviceCreateIOProcIDWithBlock(&procID, appareil, nil) { _, _, _, _, _ in }
        return statut == noErr ? procID : nil
    }

    func arreter() {
        if let procID = ioProcID {
            AudioDeviceStop(agregatID, procID)
            AudioDeviceDestroyIOProcID(agregatID, procID)
            ioProcID = nil
        }
        if agregatID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(agregatID)
            agregatID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }
}

/// Petits utilitaires pour lire et écrire des propriétés Core Audio.
private enum CoreAudio {
    static let adresseMuet = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )

    static let adresseVolume = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain
    )

    static func sortieParDefaut() -> AudioDeviceID? {
        let adresse = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return lire(AudioObjectID(kAudioObjectSystemObject), adresse, defaut: AudioDeviceID(0))
    }

    static func uid(de appareil: AudioDeviceID) -> String? {
        let adresse = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let valeur: Unmanaged<CFString>? = lire(appareil, adresse, defaut: nil) ?? nil
        return valeur?.takeRetainedValue() as String?
    }

    static func lire<T>(_ objet: AudioObjectID, _ adresse: AudioObjectPropertyAddress, defaut: T) -> T? {
        var adresse = adresse
        var valeur = defaut
        var taille = UInt32(MemoryLayout<T>.size)
        let statut = AudioObjectGetPropertyData(objet, &adresse, 0, nil, &taille, &valeur)
        return statut == noErr ? valeur : nil
    }

    static func ecrire<T>(_ objet: AudioObjectID, _ adresse: AudioObjectPropertyAddress, _ valeur: T) -> Bool {
        var adresse = adresse
        var valeur = valeur
        let statut = AudioObjectSetPropertyData(objet, &adresse, 0, nil, UInt32(MemoryLayout<T>.size), &valeur)
        return statut == noErr
    }
}
