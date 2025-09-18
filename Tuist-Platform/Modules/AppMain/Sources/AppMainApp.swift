import FeatureHome
import SwiftUI

@main
struct AppMainApp: App {
    var body: some Scene {
        WindowGroup {
            Text(AppMainFixtureContent.homeTitle)
        }
    }
}

enum AppMainFixtureContent {
    static let homeTitle = FeatureHome().title()
}
