import Foundation

actor LocalAIPipeline {
    static let shared = LocalAIPipeline()

    private var generationCounter = 0
    private var embeddingCounter = 0
    private var vectorSearchCounter = 0
    private var reflectionCounter = 0
    private var importCounter = 0

    func runGeneration<T>(_ work: @escaping () throws -> T) async throws -> T {
        generationCounter += 1
        let id = generationCounter
        #if DEBUG
        print("🧠 Generation queued id=\(id)")
        #endif
        let result: T = try await runOnBackground(qos: .userInitiated) {
            #if DEBUG
            print("🧠 Generation started id=\(id) main_thread=\(Thread.isMainThread)")
            #endif
            return try work()
        }
        #if DEBUG
        print("🧠 Generation finished id=\(id)")
        #endif
        return result
    }

    func runEmbedding<T>(_ work: @escaping () throws -> T) async throws -> T {
        embeddingCounter += 1
        let id = embeddingCounter
        #if DEBUG
        print("🧠 Embedding queued id=\(id)")
        #endif
        let result: T = try await runOnBackground(qos: .userInitiated) {
            #if DEBUG
            print("🧠 Embedding started id=\(id) main_thread=\(Thread.isMainThread)")
            #endif
            return try work()
        }
        #if DEBUG
        print("🧠 Embedding finished id=\(id)")
        #endif
        return result
    }

    func runVectorSearch<T>(_ work: @escaping () throws -> T) async throws -> T {
        vectorSearchCounter += 1
        let id = vectorSearchCounter
        #if DEBUG
        print("🧠 Vector search queued id=\(id)")
        #endif
        let result: T = try await runOnBackground(qos: .utility) {
            #if DEBUG
            print("🧠 Vector search started id=\(id) main_thread=\(Thread.isMainThread)")
            #endif
            return try work()
        }
        #if DEBUG
        print("🧠 Vector search finished id=\(id)")
        #endif
        return result
    }

    func runReflection<T>(_ work: @escaping () throws -> T) async throws -> T {
        reflectionCounter += 1
        let id = reflectionCounter
        let result: T = try await runOnBackground(qos: .utility) {
            #if DEBUG
            print("🧠 Reflection work started id=\(id) main_thread=\(Thread.isMainThread)")
            #endif
            return try work()
        }
        #if DEBUG
        print("🧠 Reflection work finished id=\(id)")
        #endif
        return result
    }

    func runImportParse<T>(_ work: @escaping () throws -> T) async throws -> T {
        importCounter += 1
        let id = importCounter
        let result: T = try await runOnBackground(qos: .utility) {
            #if DEBUG
            print("🧠 Import parse started id=\(id) main_thread=\(Thread.isMainThread)")
            #endif
            return try work()
        }
        #if DEBUG
        print("🧠 Import parse finished id=\(id)")
        #endif
        return result
    }

    private func runOnBackground<T>(
        qos: DispatchQoS.QoSClass,
        work: @escaping () throws -> T
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: qos).async {
                do {
                    continuation.resume(returning: try work())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
