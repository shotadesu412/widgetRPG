import SwiftUI

/// 下部メニューのタブバー(購入UIパックの絵で描く)。
///
/// 標準の `TabView` はタブバーの見た目をほとんど変えられず、
/// システムのブラー背景がドット絵の中で浮くため自前で描く。
/// アセットパック以外のテーマでは従来どおり標準の `TabView` を使う。
struct PixelTabBar: View {
    struct Item: Identifiable {
        let id: Int
        let title: String
        let symbol: String
    }

    @Binding var selection: Int
    let items: [Item]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let selected = item.id == selection
                Button {
                    selection = item.id
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 17))
                        Text(item.title)
                            .font(.system(size: 10, weight: selected ? .bold : .regular))
                    }
                    .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        // 選択中だけ枠を出す。非選択にも同じ絵を薄く敷くと
                        // 5つ並んだとき枠だらけになって読みにくい
                        selected ? UIPack.panelThin : nil
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(UIPack.panel)
        // ホームインジケータ領域は枠を伸ばさず、下地の色だけで埋める
        // (枠ごと伸ばすと画面外に角が出て、左右に縦線だけが残る)
        .background(Palette.background.ignoresSafeArea(edges: .bottom))
    }
}
