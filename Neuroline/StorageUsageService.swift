import Foundation

struct StorageUsageSnapshot {
    let thoughtsDatabaseBytes: Int64
    let voiceFilesBytes: Int64
    let bundledModelBytes: Int64
    let totalBytes: Int64
}

final class StorageUsageService {
    func loadUsage() -> StorageUsageSnapshot {
        let db = fileSize(at: databaseURL())
        let voice = temporaryVoiceFilesSize()
        let models = bundledModelsSize()
        return StorageUsageSnapshot(
            thoughtsDatabaseBytes: db,
            voiceFilesBytes: voice,
            bundledModelBytes: models,
            totalBytes: db + voice + models
        )
    }

    func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: bytes)
    }

    private func databaseURL() -> URL {
        let appSupport = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return (appSupport ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("Neuroline", isDirectory: true)
            .appendingPathComponent("neuroline.sqlite")
    }

    private func temporaryVoiceFilesSize() -> Int64 {
        let temp = FileManager.default.temporaryDirectory
        guard let files = try? FileManager.default.contentsOfDirectory(at: temp, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        return files
            .filter { $0.lastPathComponent.hasPrefix("mindline_voice_") && $0.pathExtension == "wav" }
            .reduce(0) { $0 + fileSize(at: $1) }
    }

    private func bundledModelsSize() -> Int64 {
        var total: Int64 = 0
        let modelFiles = [
            (WhisperModelConfig.fileName, WhisperModelConfig.fileExtension),
            (LlamaEmbeddingModelConfig.fileName, LlamaEmbeddingModelConfig.fileExtension),
            (LlamaGenerationModelConfig.fileName, LlamaGenerationModelConfig.fileExtension)
        ]
        for (name, ext) in modelFiles {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Models")
                ?? Bundle.main.url(forResource: name, withExtension: ext) {
                total += fileSize(at: url)
            }
        }
        return total
    }

    private func fileSize(at url: URL) -> Int64 {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else {
            return 0
        }
        return size.int64Value
    }
}
