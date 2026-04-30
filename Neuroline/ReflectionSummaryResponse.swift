import Foundation

struct ReflectionSummaryResponse: Decodable {
    let title: String
    let summary: String
    let typeLabel: String?
}
