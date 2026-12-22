import SwiftUI

@main
struct PelicanRide3DApp: App {
    @StateObject private var state = AppState()
    @StateObject private var director = Director()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .environmentObject(director)
                .frame(minWidth: 980, minHeight: 620)
                .onAppear { director.bind(state: state) }
        }
        .defaultSize(width: 1360, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
