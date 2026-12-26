import Foundation

public enum AudioGate {
    /// Vrai si au moins une fenêtre de 30 ms dépasse le niveau du silence.
    /// Whisper invente du texte quand on lui donne du silence : on ne l'appelle pas.
    public static func containsSound(_ samples: [Float], threshold: Float = 0.002) -> Bool {
        let window = 480
        var start = 0
        while start + window <= samples.count {
            if rms(samples[start..<start + window]) > threshold { return true }
            start += window
        }
        return false
    }

    public static func rms(_ samples: ArraySlice<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        return (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    }
}
