import SwiftUI

/// 下部メニュー: ホーム / ダンジョン / オトモ / キャラ / パーティ
struct RootView: View {
    // 開発用: 環境変数 START_TAB で初期タブを指定できる(0=ホーム 〜 4=パーティ)
    @State private var selection = Int(ProcessInfo.processInfo.environment["START_TAB"] ?? "") ?? 0
    // 開発用: DEV_BATTLE=1 / DEV_GACHA=1 / DEV_EGG=1 で起動時に各ツールを開く
    @State private var showDevBattle = ProcessInfo.processInfo.environment["DEV_BATTLE"] == "1"
    @State private var showDevGacha = ProcessInfo.processInfo.environment["DEV_GACHA"] == "1"
    @State private var showDevEgg = ProcessInfo.processInfo.environment["DEV_EGG"] == "1"

    var body: some View {
        content
            .fullScreenCover(isPresented: $showDevBattle) {
                DevBattleView()
                    .preferredColorScheme(.dark)
            }
            .fullScreenCover(isPresented: $showDevGacha) {
                DevGachaView()
            }
            .fullScreenCover(isPresented: $showDevEgg) {
                DevEggView()
            }
    }

    private static let tabs: [PixelTabBar.Item] = [
        .init(id: 0, title: "ホーム", symbol: "house.fill"),
        .init(id: 1, title: "ダンジョン", symbol: "map.fill"),
        .init(id: 2, title: "オトモ", symbol: "pawprint.fill"),
        .init(id: 3, title: "キャラ", symbol: "person.3.fill"),
        .init(id: 4, title: "パーティ", symbol: "flag.fill"),
    ]

    @ViewBuilder
    private var content: some View {
        if UITheme.panelStyle == .assetPack {
            // 自前のタブバー(標準 TabView はブラー背景がドット絵の中で浮くため)。
            //
            // 各画面は NavigationStack を持っており、NavigationStack は safe area を
            // 張り直すため、ここで safeAreaInset を付けても中の ScrollView には
            // 伝わらない。そこで**画面側に下余白を直接与えて**バーに隠れないようにする。
            VStack(spacing: 0) {
                ZStack {
                    switch selection {
                    case 1: DungeonView()
                    case 2: OtomoView()
                    case 3: CharacterListView()
                    case 4: PartyView()
                    default: HomeView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                PixelTabBar(selection: $selection, items: Self.tabs)
            }
            .background(Palette.background)
            .ignoresSafeArea(.keyboard)
        } else {
            TabView(selection: $selection) {
                HomeView()
                    .tabItem { Label("ホーム", systemImage: "house.fill") }
                    .tag(0)
                DungeonView()
                    .tabItem { Label("ダンジョン", systemImage: "map.fill") }
                    .tag(1)
                OtomoView()
                    .tabItem { Label("オトモ", systemImage: "pawprint.fill") }
                    .tag(2)
                CharacterListView()
                    .tabItem { Label("キャラ", systemImage: "person.3.fill") }
                    .tag(3)
                PartyView()
                    .tabItem { Label("パーティ", systemImage: "flag.fill") }
                    .tag(4)
            }
            .background(Palette.background)
        }
    }
}

#Preview {
    RootView()
        .environmentObject(GameViewModel())
        .preferredColorScheme(.dark)
}
