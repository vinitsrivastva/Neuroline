import Foundation

enum ImportSource: String, Codable, Equatable {
    case pastedText
    case textFile
    case markdownFile
}

struct ImportedThoughtDraft: Identifiable, Equatable {
    let id: String
    let content: String
    let sourceLabel: String?
    let detectedDate: Date?
    var selected: Bool
    let suggestedType: ThoughtType?
    let suggestedTags: [String]
}

struct ImportPreviewResult {
    let drafts: [ImportedThoughtDraft]
    let originalSource: ImportSource
    let createdAt: Date
}
