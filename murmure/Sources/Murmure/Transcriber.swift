import Foundation
import MurmureCore
import whisper

/// Enveloppe de whisper.cpp. Tout passe par une file unique : le contexte n'est pas thread-safe.
final class Transcriber {
    struct Options {
        var language: String
        var vocabulary: String
        var removeFillers: Bool
    }

    private let queue = DispatchQueue(label: "murmure.whisper", qos: .userInitiated)
    private var context: OpaquePointer?

    func load(_ model: WhisperModel, completion: @escaping (Result<Void, Error>) -> Void) {
        queue.async {
            if let old = self.context { whisper_free(old) }
            var params = whisper_context_default_params()
            #if arch(arm64)
            params.use_gpu = ProcessInfo.processInfo.environment["MURMURE_CPU"] == nil
            #else
            params.use_gpu = false // Metal est peu fiable sur les GPU des Mac Intel.
            #endif
            self.context = whisper_init_from_file_with_params(model.localURL.path, params)
            completion(self.context == nil ? .failure(MurmureError("Impossible de charger le modèle.")) : .success(()))
        }
    }

    /// `samples` : mono, 16 kHz.
    func transcribe(_ samples: [Float], options: Options, completion: @escaping (Result<String, Error>) -> Void) {
        queue.async { completion(Result { try self.run(samples, options) }) }
    }

    /// À appeler avant de quitter : libère proprement les ressources Metal.
    func unload() {
        queue.sync {
            if let context { whisper_free(context) }
            context = nil
        }
    }

    private func run(_ input: [Float], _ options: Options) throws -> String {
        guard let context else { throw MurmureError("Le modèle n'est pas chargé.") }
        guard AudioGate.containsSound(input) else { return "" }

        // Whisper ignore les extraits de moins d'une seconde : on complète avec du silence.
        var samples = input
        if samples.count < 20_000 {
            samples += [Float](repeating: 0, count: 20_000 - samples.count)
        }

        let vocabulary = options.vocabulary.trimmingCharacters(in: .whitespacesAndNewlines)
        let language = strdup(options.language)
        let prompt = vocabulary.isEmpty ? nil : strdup("Vocabulaire : \(vocabulary).")
        defer { free(language); free(prompt) }

        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        params.n_threads = Int32(max(1, min(8, ProcessInfo.processInfo.activeProcessorCount - 2)))
        params.language = UnsafePointer(language)
        params.initial_prompt = prompt.map { UnsafePointer($0) }
        params.no_context = true
        params.suppress_nst = true
        params.print_progress = false
        params.print_realtime = false
        params.print_timestamps = false
        params.print_special = false

        guard whisper_full(context, params, samples, Int32(samples.count)) == 0 else {
            throw MurmureError("La transcription a échoué.")
        }
        let raw = (0..<whisper_full_n_segments(context))
            .compactMap { whisper_full_get_segment_text(context, $0).map { String(cString: $0) } }
            .joined()
        return TextCleaner.clean(raw, removeFillers: options.removeFillers)
    }
}
