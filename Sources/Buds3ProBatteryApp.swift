import SwiftUI

@main
struct Buds3ProBatteryApp: App {
    @StateObject private var scanner = BudsScanner()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(scanner)
                .preferredColorScheme(.dark)
        }
    }
}
