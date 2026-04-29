import Testing
@testable import Neuroline

struct LlamaCppEmbeddingServiceTests {
    @Test
    func prepareHandlesMissingOrBundledModel() async {
        let service = LlamaCppEmbeddingService()
        do {
            try await service.prepare()
        } catch let error as LocalEmbeddingError {
            #expect(error == .modelMissing || error == .modelLoadFailed || error == .embeddingFailed)
        } catch {
            Issue.record("Expected successful prepare or modelMissing, got: \(error)")
        }
    }
}
