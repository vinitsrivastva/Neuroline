import Foundation

protocol MemoryLinkRepository {
    func createLinks(_ links: [MemoryLink]) async throws
    func fetchLinks(for sourceThoughtId: String) async throws -> [MemoryLink]
    func countLinks(for sourceThoughtId: String) async throws -> Int
    func fetchLinkedThoughts(for sourceThoughtId: String) async throws -> [Thought]
    func deleteLinks(for sourceThoughtId: String) async throws
    func countAllLinks() async throws -> Int
    func deleteAllLinks() async throws
}
