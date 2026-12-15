import SwiftUI

@main
struct LuckyTwelveApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup("十二灯弹珠台") {
            RootView()
                .environmentObject(store)
        }
        .defaultSize(width: 1530, height: 960)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
