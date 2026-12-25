import SwiftUI

@main
struct Buds3ProBatteryApp: App {
    @StateObject private var store: BudsStore
    @Environment(\.scenePhase) private var phase

    init() {
        Notifier.shared.start()
        // Created here, not lazily by the first screen, so Bluetooth also runs
        // when iOS launches the app in the background.
        let store = BudsStore()
        _store = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .onChange(of: phase) { store.setActive($0 != .background) }
        }
    }
}

private struct RootView: View {
    @EnvironmentObject private var store: BudsStore

    var body: some View {
        ZStack {
            AuroraBackground()
            if store.isSetUp {
                ContentView()
            } else {
                PairingView()
            }
        }
        .animation(.easeInOut(duration: 0.4), value: store.isSetUp)
        .onAppear { store.setActive(UIApplication.shared.applicationState != .background) }
    }
}
