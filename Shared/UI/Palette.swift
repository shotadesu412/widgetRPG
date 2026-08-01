import SwiftUI

/// 暗めのダークファンタジー基調の配色(紺 + シアン)。
/// 強調色は購入UIパック(Blue テーマ)の枠線 #00DCFF に合わせている
enum Palette {
    static let background = Color(red: 0.08, green: 0.09, blue: 0.13)
    static let panel = Color(red: 0.13, green: 0.14, blue: 0.20)
    static let panelBorder = Color(red: 0.20, green: 0.34, blue: 0.44)
    /// 見出し・強調のシアン。アセットパック(Blue テーマ)の枠線 #00DCFF に合わせている
    static let accent = Color(red: 0.00, green: 0.86, blue: 1.00)
    static let textPrimary = Color(red: 0.92, green: 0.91, blue: 0.88)
    static let textSecondary = Color(red: 0.62, green: 0.63, blue: 0.68)
    static let danger = Color(red: 0.85, green: 0.30, blue: 0.30)
    static let hpGreen = Color(red: 0.35, green: 0.75, blue: 0.40)

    static func elementColor(_ element: Element) -> Color {
        switch element {
        case .fire: Color(red: 0.90, green: 0.45, blue: 0.25)
        case .water: Color(red: 0.35, green: 0.60, blue: 0.90)
        case .electric: Color(red: 0.95, green: 0.85, blue: 0.35)
        case .dark: Color(red: 0.60, green: 0.45, blue: 0.85)
        case .wind: Color(red: 0.45, green: 0.80, blue: 0.60)
        }
    }

    /// 毒状態の表示色(紫)
    static let poison = Color(red: 0.66, green: 0.35, blue: 0.80)

    /// ATBゲージ: 行動に近づくほど緑→赤へ
    static func atbColor(progress: Double) -> Color {
        let p = min(max(progress, 0), 1)
        return Color(hue: 0.33 * (1.0 - p), saturation: 0.8, brightness: 0.85)
    }

    static func rarityColor(_ rarity: Rarity) -> Color {
        switch rarity {
        case .star1: Color(red: 0.65, green: 0.65, blue: 0.65)
        case .star2: Color(red: 0.55, green: 0.75, blue: 0.95)
        case .star3: accent
        }
    }
}

/// UIテーマの仮置き設定。
///
/// パネルの見た目は3段階を切り替えられる。**購入アセットが合わなければ
/// `panelStyle` を1行変えるだけで前の見た目に戻せる**(旧アセットは消していない)。
enum UITheme {
    /// パネルの見た目。困ったらここを `.legacyFrame` か `.rounded` に戻す
    enum PanelStyle {
        case assetPack   // 購入アセット(Pixel UI & HUD / Blue)
        case legacyFrame // 自前で切り出した ui_frame
        case rounded     // 素の角丸パネル
    }
    static let panelStyle: PanelStyle = .assetPack

    /// ホームを村シーン(建物タップ式)にする。false で従来のリスト表示に戻る
    static let useVillageHome = true

    /// 旧コード互換(ドット絵フレームを使っているか)
    static var usePixelPanelFrame: Bool { panelStyle != .rounded }
}

// MARK: - 購入アセット(Pixel UI & HUD / Blue)の 9-slice 定義
//
// 素材は `Tools/import_ui_pack.py` が **整数倍(x2)にプリスケールして**取り込む。
// パックは 1px=1ドットなので、そのまま置くと枠1pxの素材が画面上で 1pt の
// 髪の毛のような線になってしまう。先に2倍しておくことで 1ドット=2pt になり、
// 枠が見える太さになる(NEAREST 拡大なのでドットは崩れない)。
//
// したがって **ここの cap も2倍した値**を書く。取り込み倍率を変えたら
// import_ui_pack.py の scale と両方を直すこと。
// resizable(capInsets:) はポイント単位で伸縮するため、interpolation(.none) を
// 必ず付けてドットのぼけを防ぐ。
enum UIPack {
    static func nineSlice(_ name: String, cap: EdgeInsets) -> some View {
        Image(name)
            .resizable(capInsets: cap, resizingMode: .stretch)
            .interpolation(.none)
    }

    private static func inset(_ v: CGFloat) -> EdgeInsets {
        EdgeInsets(top: v, leading: v, bottom: v, trailing: v)
    }

    // cap はすべて実測値の2倍。目分量で決めると角が引き伸ばされて潰れる
    /// PanelLarge: 2px のシアン枠 + 角丸(実測3) → 6
    static let panelCap     = inset(6)
    /// Card: 上だけ3px、他は2px(実測)→ 上8/他6
    static let cardCap      = EdgeInsets(top: 8, leading: 6, bottom: 6, trailing: 6)
    /// GridPanelInner: 1px 枠(実測2)→ 4
    static let slotCap      = inset(4)
    /// GridPanelFrame: 枠の実厚 4px → 8。小さくすると枠が伸びて太い帯になる
    static let slotFrameCap = inset(8)
    /// ButtonA: 2px 枠 + 角丸(実測3)→ 6
    static let buttonCap    = inset(6)
    /// BossBarABackground: 横の実測4 + 角丸 → 10。
    /// 高さ16pt しかないので縦は伸ばさない(上下 cap 0)
    static let barCap       = EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10)

    /// 通常のパネル(太めのシアン枠)
    static var panel: some View { nineSlice("ui_pack_panel", cap: panelCap) }
    /// 細枠のパネル(枠を細くしたいときの差し替え先)
    static var panelThin: some View { nineSlice("ui_pack_panel_thin", cap: panelCap) }
    /// 一覧のカード(横4列グリッド用)
    static var card: some View { nineSlice("ui_pack_card", cap: cardCap) }
    /// 装備・持ち物のスロット
    static var slot: some View { nineSlice("ui_pack_slot", cap: slotCap) }
    /// 選択中を示す枠(中央が透明。塗り潰しの GridPanel だと下地の暗さが飛ぶ)
    static var slotFrame: some View { nineSlice("ui_pack_slot_frame", cap: slotFrameCap) }
    /// ボタン
    static func button(pressed: Bool) -> some View {
        nineSlice(pressed ? "ui_pack_button_pressed" : "ui_pack_button", cap: buttonCap)
    }
    /// バーの下地(溝)
    static var barBackground: some View { nineSlice("ui_pack_bar_bg", cap: barCap) }
}

/// 2択以上の切り替え(標準の segmented Picker の置き換え)。
/// 選択中はシアン枠のパネル、非選択は同じ絵を沈ませて表す。
/// アセットパック以外のテーマでは従来のカプセル型で描く。
struct PixelSegmentedControl<T: Hashable>: View {
    @Binding var selection: T
    let items: [(value: T, label: String)]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.value) { item in
                let selected = item.value == selection
                Button { selection = item.value } label: {
                    Text(item.label)
                        .font(.system(size: 14, weight: selected ? .bold : .regular))
                        .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(background(selected: selected))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func background(selected: Bool) -> some View {
        switch UITheme.panelStyle {
        case .assetPack:
            // タブ素材(TabTop)は上向き専用で下辺が開いているため、
            // 横並びの切り替えには四辺が閉じたパネルを使う。
            // 選択中だけシアン枠、非選択は沈ませる
            UIPack.panelThin.opacity(selected ? 1 : 0.35)
        case .legacyFrame, .rounded:
            Capsule().fill(selected ? Palette.panel : Palette.background)
                .overlay(Capsule().stroke(
                    selected ? Palette.accent : Palette.panelBorder, lineWidth: 1))
        }
    }
}

/// HP・経験値などの値バー。
/// パックの下地(溝)の内側を色で塗る2層構成。素材の塗り(Fill)は幅が固定で
/// 伸ばすと目盛りがずれるため、塗りは単色にして下地だけ素材を使う。
struct PixelValueBar: View {
    /// 0...1
    var value: Double
    var color: Color = Palette.hpGreen
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                if UITheme.panelStyle == .assetPack {
                    UIPack.barBackground
                    Rectangle()
                        .fill(color)
                        .frame(width: max(0, geo.size.width - 8) * clamped)
                        .frame(height: height * 0.4)
                        .offset(x: 4)
                } else {
                    Capsule().fill(Palette.panel)
                    Capsule().fill(color)
                        .frame(width: geo.size.width * clamped)
                }
            }
        }
        .frame(height: height)
    }

    private var clamped: Double { min(max(value, 0), 1) }
}

/// パックのボタン絵を使うボタンスタイル。
/// `.buttonStyle(PixelButtonStyle())` で適用する。
/// アセットパック以外のテーマでは従来のカプセル型で描く
struct PixelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(configuration.isPressed ? Palette.textSecondary : Palette.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)

        switch UITheme.panelStyle {
        case .assetPack:
            label.background(UIPack.button(pressed: configuration.isPressed))
        case .legacyFrame, .rounded:
            label.background(
                Capsule().fill(configuration.isPressed ? Palette.accent : Palette.panel)
                    .overlay(Capsule().stroke(Palette.panelBorder, lineWidth: 1))
            )
        }
    }
}

/// 枠付きのパネル(共通の見た目)
struct PanelBackground: ViewModifier {
    func body(content: Content) -> some View {
        switch UITheme.panelStyle {
        case .assetPack:
            // 枠が 4pt ぶんあるので、文字が枠に近づきすぎないよう余白を広めに取る
            content
                .padding(16)
                .background(UIPack.panel)
        case .legacyFrame:
            // 自前フレーム: 9-slice(四隅の宝石は固定、辺と内側を伸縮)
            content
                .padding(14)
                .background(
                    Image("ui_frame")
                        .resizable(
                            capInsets: EdgeInsets(top: 22, leading: 22, bottom: 22, trailing: 22),
                            resizingMode: .stretch)
                        .interpolation(.none)
                )
        case .rounded:
            // 素の角丸パネル(最終的な引き返し先)
            content
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Palette.panel)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Palette.panelBorder, lineWidth: 1)
                        )
                )
        }
    }
}

/// 一覧の1マス(キャラ・オトモ・装備・パーティの横4列グリッド用)。
/// アセットパック以外のときは従来の角丸で描く
struct PixelCardBackground: ViewModifier {
    var selected = false
    func body(content: Content) -> some View {
        switch UITheme.panelStyle {
        case .assetPack:
            // 一覧のマスは小さいので、パネルより枠の細い panel_thin を下地にする。
            // 装備中は中央が透明な枠(GridPanelFrame)を重ねる
            // (塗り潰しの GridPanel を重ねると下地の暗さが飛んでしまう)
            content
                .padding(8)
                .background(UIPack.panelThin)
                .overlay(
                    selected ? UIPack.slotFrame.allowsHitTesting(false) : nil
                )
        case .legacyFrame, .rounded:
            content
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Palette.panel)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(selected ? Palette.accent : Palette.panelBorder,
                                        lineWidth: selected ? 2 : 1)
                        )
                )
        }
    }
}

extension View {
    func panelStyle() -> some View {
        modifier(PanelBackground())
    }

    /// 一覧カードの見た目(横4列グリッド)
    func pixelCardStyle(selected: Bool = false) -> some View {
        modifier(PixelCardBackground(selected: selected))
    }
}
