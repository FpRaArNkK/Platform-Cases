import ProjectDescription

/// iOS Deployment Target
public enum ModuleDeploymentTarget {
    case iOS16
    case iOS17
    case iOS18
    
    var toTuist: ProjectDescription.DeploymentTargets {
        let version: String
        switch self {
        case .iOS16: version = "16.0"
        case .iOS17: version = "17.0"
        case .iOS18: version = "18.0"
        }
        return .iOS(version)
    }
}
