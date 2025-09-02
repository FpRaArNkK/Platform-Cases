import ProjectDescription

extension Dependencies {
    public static let appMain: [AppDependency] = [
        .feature("FeatureHome"),
        .core("CoreNetwork"),
        .core("CorePersistence"),
    ]
}
