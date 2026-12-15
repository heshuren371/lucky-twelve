import SwiftUI

@main
struct LuckyTwelve3DApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup("十二灯 · 三维弹珠台") {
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
