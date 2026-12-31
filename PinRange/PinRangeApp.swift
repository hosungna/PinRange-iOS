import SwiftUI

@main
struct PinRangeApp: App {
    @StateObject private var ads = AdsManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ads)
                .preferredColorScheme(.dark)
                .onAppear { ads.start() }
        }
    }
}
