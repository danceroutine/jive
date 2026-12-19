private import ExecuTorch
import Foundation

/// FUTO's Honorable Sturgeon encoder and Magic Macaw English decoder.
/// ExecuTorch reuses its output buffers. The lock protects both modules until the result is copied.
public final class SwipeModel: @unchecked Sendable {
    private let lock = NSLock()
    private let encoder: Module
    private let decoder: Module
    private let layout: Tensor<Float>
    private let mask: Tensor<Bool>

    public enum Failure: Error { case invalidInput, invalidOutput }

    /// Centers are in a...z order, measured in key pitches on the three-row keyboard.
    public init(directory: URL, centers: [SIMD2<Float>]) throws {
        guard centers.count == 26 else { throw Failure.invalidInput }
        encoder = Module(filePath: directory.appending(path: "HonorableSturgeon.pte").path)
        decoder = Module(filePath: directory.appending(path: "MagicMacaw.pte").path)
        var keys = [Float](repeating: 0, count: 128)
        for (i, key) in centers.enumerated() {
            keys[i * 2] = key.x / 10
            keys[i * 2 + 1] = key.y / 3
        }
        layout = Tensor(keys, shape: [1, 64, 2])
        mask = Tensor((0..<64).map { $0 < 26 }, shape: [1, 64])
        try encoder.load("forward")
        try decoder.load("forward")
    }

    /// Returns 32 consecutive distributions over a...z and the CTC blank, in log space.
    public func predict(_ points: [SIMD2<Float>]) throws -> [Float] {
        guard points.count >= 2 else { throw Failure.invalidInput }
        var samples = [Float](repeating: 0, count: 128)
        for i in 0..<64 {
            let position = Float(i) * Float(points.count - 1) / 63
            let index = min(Int(position), points.count - 2)
            let p = points[index] + (points[index + 1] - points[index]) * (position - Float(index))
            samples[i] = p.x / 10
            samples[64 + i] = p.y / 3
        }
        return try lock.withLock {
            let encoded: [Value] = try encoder.forward(Tensor(samples, shape: [1, 2, 64]), layout, mask)
            guard encoded.count == 3,
                let emissions: Tensor<Float> = encoded[0].tensor(), emissions.count == 32 * 65,
                let features: Tensor<Float> = encoded[1].tensor(), features.count == 32 * 64,
                let gates: Tensor<Float> = encoded[2].tensor(), gates.count == 32
            else { throw Failure.invalidOutput }

            // Each decoder frame contains 26 letter scores, the encoder's blank, 64 features and a gate.
            let letters = emissions.withUnsafeBytes { Array($0) }
            let coefficients = features.withUnsafeBytes { Array($0) }
            let weights = gates.withUnsafeBytes { Array($0) }
            var input = [Float]()
            input.reserveCapacity(32 * 92)
            for frame in 0..<32 {
                let start = frame * 65
                input.append(contentsOf: letters[start..<(start + 26)])
                input.append(letters[start + 64])
                input.append(contentsOf: coefficients[(frame * 64)..<(frame * 64 + 64)])
                input.append(weights[frame])
            }
            let result: [Value] = try decoder.forward(Tensor(input, shape: [1, 32, 92]))
            guard let output: Tensor<Float> = result.first?.tensor(), output.count == 32 * 27 else {
                throw Failure.invalidOutput
            }
            let scores = output.withUnsafeBytes { Array($0) }
            guard scores.allSatisfy(\.isFinite) else { throw Failure.invalidOutput }
            return scores
        }
    }
}
