import SwiftUI

@main
struct WinkKeysApp: App {
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .preferredColorScheme(.dark)       // light status bar text on red
        }
    }
}

private struct RootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        switch router.screen {
        case .rhythmMenu:
            RhythmMenuView()
        case .rhythm(let song, let level, let round):
            RhythmFlowView(flow: RhythmFlow(song: song, level: level, router: router)).id(round)
        }
    }
}
