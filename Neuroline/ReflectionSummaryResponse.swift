import Foundation

struct ReflectionSummaryResponse: Decodable {
    let title: String
    let summary: String
    let typeLabel: String?
    /// Gentle self-reflection question; required for on-device model acceptance.
    let reflect: String?
}
