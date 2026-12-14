import Foundation

/// A touch starting on an alphabetic key. A small loop distinguishes a one-key swipe from a tap.
struct LetterStroke {
    private(set) var points: [QWERTY.Point] = []
    private(set) var isSwipe = false
    private var travel: Float = 0

    mutating func append(_ point: QWERTY.Point) {
        if let last = points.last {
            let delta = last - point
            let distance = (delta * delta).sum().squareRoot()
            if distance < 0.012 { return }
            travel += distance
        }
        points.append(point)
        if let origin = points.first {
            let delta = origin - point
            isSwipe = isSwipe || (delta * delta).sum() > 0.32 || travel > 0.90
        }
    }

    var trace: [QWERTY.Point]? {
        guard isSwipe, let first = points.first else { return nil }
        let key = QWERTY.nearest(first)
        if points.allSatisfy({ QWERTY.nearest($0) == key }) {
            return [QWERTY.centers[key], QWERTY.centers[key]]
        }
        return points
    }
}
