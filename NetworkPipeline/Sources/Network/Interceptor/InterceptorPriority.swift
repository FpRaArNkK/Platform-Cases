import Foundation

/// 인터셉터의 우선순위 정의
enum InterceptorPriority: Int, Comparable, Sendable {
    case highest = 1
    case high = 2
    case normal = 3
    case low = 4
    case lowest = 5

    static func < (lhs: InterceptorPriority, rhs: InterceptorPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
