import Foundation

/// One independently reported battery.
enum Channel: String, CaseIterable, Codable {
    case left = "l", right = "r", box = "c"

    var title: String {
        switch self {
        case .left: return "Left"
        case .right: return "Right"
        case .box: return "Case"
        }
    }
}
