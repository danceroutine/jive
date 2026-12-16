import Foundation
import SwipeRuntime

extension SwipeModel: SwipePredicting {}

enum EnglishSwipeModel {
    static func load(from directory: URL? = Bundle.main.resourceURL) throws -> any SwipePredicting {
        guard let directory else { throw CocoaError(.fileNoSuchFile) }
        let centers = QWERTY.letters.indices.sorted { QWERTY.letters[$0] < QWERTY.letters[$1] }
        return try SwipeModel(directory: directory, centers: centers.map { QWERTY.centers[$0] })
    }
}
