import SwiftUI

@main
struct BatidaApp: App {
    @StateObject private var engine = AudioEngine()
    @StateObject private var store = ProjectStore()
    @StateObject private var kits = DrumKitStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .environmentObject(store)
                .environmentObject(kits)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .onAppear {
                    store.attach(engine)
                    kits.attach(engine)
                }
        }
    }
}
