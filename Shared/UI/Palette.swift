import SwiftUI

/// 暗めのダークファンタジー基調の配色(参考画像の紺+金)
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
        case assetPack   // 購入アセット(Pixel UI & HUD / Gold)
        case legacyFrame // 自前で切り出した ui_frame
        case rounded     // 素の角丸パネル
    }
    static let panelStyle: PanelStyle = .assetPack

    /// ホームを村シーン(建物タップ式)にする。false で従来のリスト表示に戻る
    static let useVillageHome = true

    /// 旧コード互換(ドット絵フレームを使っているか)
    static var usePixelPanelFrame: Bool { panelStyle != .rounded }
}

// MARK: - 購入アセット(Pixel UI & HUD)の 9-slice 定義
//
// アセットは 1px = 1ドットで保存されている。SwiftUI の resizable(capInsets:) は
// ポイント単位で伸縮するため、**必ず interpolation(.none) を付けて**
// ドットがぼけないようにする(既存の ui_frame にも同じ問題があった)。
enum UIPack {
    /// 素材ごとの 9-slice の固定幅(実測値)。
    /// Panel は 1px 枠+2px の角の陰影なので 3、Frame は 16px の額縁
    static func nineSlice(_ name: String, cap: EdgeInsets) -> some View {
        Image(name)
            .resizable(capInsets: cap, resizingMode: .stretch)
            .interpolation(.none)
    }

    // cap はすべて実測値。目分量で決めると角が引き伸ばされて潰れる
    /// PanelOutlined: 1px の黒縁 + 1px のシアン線 + 角丸 → 3
    static let panelCap  = EdgeInsets(top: 3, leading: 3, bottom: 3, trailing: 3)
    /// Card: 上だけ 3px、他は 2px
    static let cardCap   = EdgeInsets(top: 4, leading: 3, bottom: 3, trailing: 3)
    /// GridPanelInner: 1px 枠
    static let slotCap   = EdgeInsets(top: 2, leading: 2, bottom: 2, trailing: 2)
    /// GridPanelFrame: 枠の実厚 4px。小さくすると枠が伸びて太い帯になる
    static let slotFrameCap = EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)
    /// ButtonA: 2px 枠 + 角丸。
    /// 注意: このパックの Unpressed/Pressed は**全テーマ共通のグレー**で、
    /// テーマ色が乗るのは Highlighted/Press だけ。青い見た目にするため
    /// 素の状態に Highlighted、押下に Pressed(グレー=沈んで見える)を使っている
    static let buttonCap = EdgeInsets(top: 3, leading: 3, bottom: 3, trailing: 3)

    /// 通常のパネル(シアンの細枠+暗い下地)
    static var panel: some View { nineSlice("ui_pack_panel", cap: panelCap) }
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
            // 購入アセットの細枠パネル。枠が1px なので余白は控えめでよい
            content
                .padding(12)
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
            // 装備中は中央が透明な枠(GridPanelFrame)を重ねる。
            // 塗り潰しの GridPanel を重ねると下地の暗さが飛んでしまう
            content
                .padding(6)
                .background(UIPack.card)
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
