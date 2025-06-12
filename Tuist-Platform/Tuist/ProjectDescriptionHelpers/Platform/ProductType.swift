import ProjectDescription

/// 모듈의 Product Type
public enum ModuleProductType {
    case staticFramework    // 기본값
    case framework          // 리소스 포함 시
    
    var toTuist: ProjectDescription.Product {
        switch self {
        case .staticFramework:
            return .staticFramework
        case .framework:
            return .framework
        }
    }
}
