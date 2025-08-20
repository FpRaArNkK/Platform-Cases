import Foundation

/// Hashable을 구현한 인터셉터 래퍼
/// 인터셉터 중복 제거를 위해 타입명 + 속성 기반 비교를 수행한다
struct HashableInterceptor: Hashable {
    let interceptor: any Interceptor

    init(_ interceptor: any Interceptor) {
        self.interceptor = interceptor
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(String(describing: type(of: interceptor)))

        let mirror = Mirror(reflecting: interceptor)
        for (_, value) in mirror.children {
            if let hashableValue = value as? any Hashable {
                hasher.combine(hashableValue)
            }
        }
    }

    static func == (lhs: HashableInterceptor, rhs: HashableInterceptor) -> Bool {
        guard String(describing: type(of: lhs.interceptor)) == String(describing: type(of: rhs.interceptor)) else {
            return false
        }

        let lhsMirror = Mirror(reflecting: lhs.interceptor)
        let rhsMirror = Mirror(reflecting: rhs.interceptor)

        for ((_, lhsValue), (_, rhsValue)) in zip(lhsMirror.children, rhsMirror.children) {
            if let lhsEquatable = lhsValue as? any Equatable,
               let rhsEquatable = rhsValue as? any Equatable {
                if !(lhsEquatable as AnyObject).isEqual(rhsEquatable as AnyObject) {
                    return false
                }
            } else {
                return false
            }
        }
        return true
    }
}
