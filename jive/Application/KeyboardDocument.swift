import Foundation

/// The same small editing surface for the host text proxy and the on-device practice field.
@MainActor protocol KeyboardDocument: AnyObject {
    var before: String? { get }
    var after: String? { get }
    var hasSelection: Bool { get }
    var allowsCorrection: Bool { get }
    func insert(_ text: String)
    func deleteOne()
    func move(_ offset: Int)
}
