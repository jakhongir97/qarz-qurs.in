import Foundation

enum ScopeContext: Hashable {
    case group(Int)
    case pair(Int)

    var id: Int {
        switch self {
        case .group(let id): return id
        case .pair(let id): return id
        }
    }

    var scopeType: ScopeType {
        switch self {
        case .group: return .group
        case .pair: return .pair
        }
    }
}
