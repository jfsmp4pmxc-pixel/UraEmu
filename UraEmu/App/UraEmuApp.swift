import SwiftUI

@main
struct UraEmuApp: App {
    @StateObject private var store = VMStore()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(store)
        }
    }
}
