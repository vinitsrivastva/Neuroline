import Foundation

struct VoiceNote: Codable, Identifiable, Equatable {
    let id: String
    let thoughtId: String
    let localAudioPath: String?
    let durationSeconds: Double
    let createdAt: Date
}
