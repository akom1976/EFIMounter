import SwiftUI

@main
struct EFIMounterApp: App {
    @StateObject private var store = EFIStore()

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(store)
        } label: {
            Image(systemName: store.hasMounted ? "externaldrive.fill.badge.checkmark" : "externaldrive")
        }
        .menuBarExtraStyle(.window)
    }
}
