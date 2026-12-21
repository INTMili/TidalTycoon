import SwiftUI

@main
struct TidalTycoonApp: App {
    @StateObject private var store = GameStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .fontDesign(.rounded)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: store.resume()
            case .background: store.pause()
            default: break
            }
        }
    }
}
