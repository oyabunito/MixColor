import CryptoKit
import Foundation

struct WhisperModel: Equatable {
    let id: String
    let title: String
    let sha256: String

    static let all = [
        WhisperModel(id: "large-v3-turbo-q5_0", title: "Précis (574 Mo)",
                     sha256: "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2"),
        WhisperModel(id: "small-q5_1", title: "Léger (190 Mo)",
                     sha256: "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb"),
    ]

    static var recommended: WhisperModel {
        #if arch(arm64)
        return all[0]
        #else
        return all[1]
        #endif
    }

    static func find(_ id: String?) -> WhisperModel? { all.first { $0.id == id } }

    var remoteURL: URL {
        URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-\(id).bin")!
    }
    var localURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Murmure/ggml-\(id).bin")
    }
    var isDownloaded: Bool { FileManager.default.fileExists(atPath: localURL.path) }
}

struct MurmureError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// Télécharge un modèle une seule fois et vérifie son empreinte.
final class ModelDownload {
    private var observation: NSKeyValueObservation?
    private var task: URLSessionDownloadTask?

    /// `progress` et `completion` sont appelés hors du fil principal.
    func start(_ model: WhisperModel, progress: @escaping (Double) -> Void,
               completion: @escaping (Result<Void, Error>) -> Void) {
        let task = URLSession.shared.downloadTask(with: model.remoteURL) { file, response, error in
            completion(Result {
                if let error { throw error }
                guard let file, (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw MurmureError("Le serveur a refusé le téléchargement du modèle.")
                }
                guard try Self.sha256(of: file) == model.sha256 else {
                    throw MurmureError("Le modèle téléchargé est corrompu.")
                }
                let folder = model.localURL.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try? FileManager.default.removeItem(at: model.localURL)
                try FileManager.default.moveItem(at: file, to: model.localURL)
            })
        }
        observation = task.progress.observe(\.fractionCompleted) { value, _ in progress(value.fractionCompleted) }
        self.task = task
        task.resume()
    }

    func cancel() { task?.cancel() }

    private static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while try autoreleasepool(invoking: {
            guard let chunk = try handle.read(upToCount: 4 << 20), !chunk.isEmpty else { return false }
            hasher.update(data: chunk)
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
