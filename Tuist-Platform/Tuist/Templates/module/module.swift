import ProjectDescription

let nameAttribute: Template.Attribute = .required("name")
let moduleTypeAttribute: Template.Attribute = .required("module_type")
let hasTestsAttribute: Template.Attribute = .optional("hasTests", default: .boolean(true))
let hasExampleAttribute: Template.Attribute = .optional("hasExample", default: .boolean(false))
let hasResourcesAttribute: Template.Attribute = .optional("hasResources", default: .boolean(false))

let modulePath = "Modules/\(nameAttribute)"
let teamPath = "Tuist/ProjectDescriptionHelpers/Team"

let template = Template(
    description: "Module scaffold (core/feature)",
    attributes: [
        nameAttribute,
        moduleTypeAttribute,
        hasTestsAttribute,
        hasExampleAttribute,
        hasResourcesAttribute
    ],
    items: [
        .file(
            path: modulePath + "/Project.swift",
            templatePath: "Project.swift.stencil"
        ),
        .file(
            path: modulePath + "/Sources/\(nameAttribute).swift",
            templatePath: "Sources/Name.swift.stencil"
        ),
        .file(
            path: modulePath + "/Tests/\(nameAttribute)Tests.swift",
            templatePath: "Tests/NameTests.swift.stencil"
        ),
        .file(
            path: modulePath + "/Examples/Sources/AppDelegate.swift",
            templatePath: "Examples/Sources/AppDelegate.swift.stencil"
        ),
        .file(
            path: modulePath + "/Examples/Resources/.gitkeep",
            templatePath: "Examples/Resources/.gitkeep"
        ),
        .file(
            path: modulePath + "/Resources/.gitkeep",
            templatePath: "Resources/.gitkeep"
        ),
        .file(
            path: teamPath + "/Dependencies+\(nameAttribute).swift",
            templatePath: "Dependencies.swift.stencil"
        )
    ]
)
