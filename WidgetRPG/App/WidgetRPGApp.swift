import SwiftUI

@main
struct WidgetRPGApp: App {
    @StateObject private var game = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 画面タイトルを見出しのドット絵フォント・強調色にそろえる。
        // UINavigationBarAppearance を丸ごと差し替えるとタイトル自体が消えるため、文字属性だけを変える
        let accent = UIColor(Palette.accent)
        let nav = UINavigationBar.appearance()
        if let large = UIFont(name: "DotGothic16-Regular", size: 32),
           let inline = UIFont(name: "DotGothic16-Regular", size: 18) {
            nav.largeTitleTextAttributes = [.font: large, .foregroundColor: accent]
            nav.titleTextAttributes = [.font: inline, .foregroundColor: accent]
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(game)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                game.processIdle()
            case .background:
                game.save()
            default:
                break
            }
        }
    }
}
