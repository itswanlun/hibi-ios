import SwiftUI

@main
@MainActor
struct HibiApp: App {
    private let repository = Result { try LocalEntryRepository() }

    var body: some Scene {
        WindowGroup {
            switch repository {
            case .success(let repository):
                CalendarScreen(repository: repository)
            case .failure:
                Text("The journal could not be opened.")
            }
        }
    }
}
