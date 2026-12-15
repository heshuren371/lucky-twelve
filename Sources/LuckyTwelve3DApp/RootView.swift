import AppKit
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        ZStack {
            ArcadeBackdrop()

            VStack(spacing: 0) {
                HeaderView()

                Spacer().frame(height: 14)

                HStack(alignment: .top, spacing: 16) {
                    SidebarView()
                        .frame(width: 228)
                        .frame(maxHeight: .infinity, alignment: .top)

                    BoardView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    ControlDeckView()
                        .frame(width: 380)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Spacer().frame(height: 12)
                FooterView()
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .accessibilityHidden(store.isHelpPresented)

            if store.isHelpPresented {
                HelpOverlay()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .frame(minWidth: 1360, minHeight: 880)
        // A focused arcade stage: larger displays get a centered cabinet rather than a stretched board.
        .frame(maxWidth: 1530, maxHeight: 960, alignment: .center)
        .preferredColorScheme(.dark)
        .background(WindowConfigurator())
        .onAppear {
            store.startAmbientAudio()
            KeyboardMonitor.shared.attach(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            store.suspendChargeForContextChange()
        }
        .animation(.easeInOut(duration: 0.18), value: store.isHelpPresented)
    }
}
