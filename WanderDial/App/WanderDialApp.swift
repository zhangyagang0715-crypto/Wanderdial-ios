import SwiftUI

@main
struct WanderDialApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var player = PlayerManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .environmentObject(player)
        }
    }
}
