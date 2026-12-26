import AppKit

/// `Murmure --transcribe fichier.wav [modèle]` : transcrit un fichier et quitte.
/// Sert aux tests automatiques, avec le même moteur que l'appli.
func transcribeFile(_ path: String, modelID: String?) throws -> String {
    let samples = try WhisperAudioConverter.samples(ofFile: path)
    let model = WhisperModel.find(modelID) ?? .recommended
    func wait<T>(_ body: (@escaping (Result<T, Error>) -> Void) -> Void) throws -> T {
        let done = DispatchSemaphore(value: 0)
        var result: Result<T, Error>!
        body { result = $0; done.signal() }
        done.wait()
        return try result.get()
    }

    let download = ModelDownload()
    if !model.isDownloaded { try wait { download.start(model, progress: { _ in }, completion: $0) } }
    let transcriber = Transcriber()
    defer { transcriber.unload() }
    try wait { transcriber.load(model, completion: $0) }
    let options = Transcriber.Options(language: "fr", vocabulary: "", removeFillers: true)
    return try wait { transcriber.transcribe(samples, options: options, completion: $0) }
}

let arguments = CommandLine.arguments
if arguments.count >= 3, arguments[1] == "--transcribe" {
    do {
        print(try transcribeFile(arguments[2], modelID: arguments.count > 3 ? arguments[3] : nil))
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("Erreur : \(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
