import Foundation

struct ThoughtEmbedding: Codable, Equatable {
    let thoughtId: String
    let vector: [Float]
    let model: String
    let dimensions: Int
    let createdAt: Date

    static func vectorToData(_ vector: [Float]) -> Data {
        var data = Data(capacity: vector.count * MemoryLayout<UInt32>.size)
        for value in vector {
            var bits = value.bitPattern.littleEndian
            withUnsafeBytes(of: &bits) { data.append(contentsOf: $0) }
        }
        return data
    }

    static func dataToVector(_ data: Data) -> [Float] {
        let elementSize = MemoryLayout<UInt32>.size
        guard !data.isEmpty, data.count % elementSize == 0 else {
            return []
        }
        var values: [Float] = []
        values.reserveCapacity(data.count / elementSize)
        for offset in stride(from: 0, to: data.count, by: elementSize) {
            let chunk = data[offset..<(offset + elementSize)]
            let bits = chunk.withUnsafeBytes { $0.load(as: UInt32.self) }
            values.append(Float(bitPattern: UInt32(littleEndian: bits)))
        }
        return values
    }
}
