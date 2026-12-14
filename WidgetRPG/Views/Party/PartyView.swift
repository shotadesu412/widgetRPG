import SwiftUI

/// キャラ編成(メインキャラ1 + オトモ2)。
/// 上半分はフィールドに編成メンバーを立たせた舞台(中央にメイン、左右にオトモ)。
/// 下半分は「キャラ | オトモ」の切り替えと4列カード一覧。
/// 一覧: タップ=編成(キャラは入れ替え)/ 長押し=詳細。舞台: タップ=外す / 長押し=詳細。
struct PartyView: View {
    @EnvironmentObject private var game: GameViewModel
    @State private var detail: PartyDetail?
    @State private var tab: PartyTab = .character

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(spacing: 0) {
            stage
            tabSwitcher
            ScrollView {
                Group {
                    switch tab {
                    case .character: characterGrid
                    case .otomo: otomoGrid
                    }
                }
                .padding()
            }
        }
        .background(Palette.background)
        .sheet(item: $detail) { d in
            switch d {
            case .character(let id): CharacterDetailView(characterID: id)
            case .otomo(let id): OtomoDetailView(otomoID: id)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - 舞台(現在の編成)

    private var stage: some View {
        let otomos = game.data.partyOtomos
        return ZStack {
            BattleFieldBackground()
            HStack(alignment: .bottom, spacing: 0) {
                otomoSlot(otomos.indices.contains(0) ? otomos[0] : nil)
                mainSlot(game.data.partyCharacters.first)
                    .padding(.bottom, 36) // メインを一段奥(上)に立たせる
                otomoSlot(otomos.indices.contains(1) ? otomos[1] : nil)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 300)
        .overlay(alignment: .topLeading) { supportNote }
    }

    private func mainSlot(_ chara: PlayerCharacter?) -> some View {
        Group {
            if let chara {
                StageMember(spriteKey: chara.jobID, name: chara.displayName,
                            sub: "Lv\(chara.level)", spriteHeight: 128)
                    .onTapGesture { game.togglePartyCharacter(chara) }
                    .onLongPressGesture { detail = .character(chara.id) }
            } else {
                EmptyStageSlot(label: "キャラ", spriteHeight: 128)
                    .onTapGesture { tab = .character }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func otomoSlot(_ otomo: Otomo?) -> some View {
        Group {
            if let otomo {
                StageMember(spriteKey: otomo.speciesID, name: otomo.displayName,
                            sub: "Lv\(otomo.level) \(otomo.rarity.stars)", spriteHeight: 80)
                    .onTapGesture { game.togglePartyOtomo(otomo) }
                    .onLongPressGesture { detail = .otomo(otomo.id) }
            } else {
                EmptyStageSlot(label: "オトモ", spriteHeight: 80)
                    .onTapGesture { tab = .otomo }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 特殊支援キャラの編成効果
    @ViewBuilder
    private var supportNote: some View {
        let supports = game.data.partyCharacters.filter { $0.job().category == .specialSupport }
        if !supports.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(supports) { chara in
                    Text("編成効果: \(chara.job().speciality)")
                        .font(.caption2)
                        .foregroundStyle(Palette.accent)
                }
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.5)))
            .padding(8)
        }
    }

    // MARK: - キャラ | オトモ 切り替え

    private var tabSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(PartyTab.allCases, id: \.self) { t in
                Button {
                    tab = t
                } label: {
                    Text(t.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(tab == t ? Palette.accent : Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(tab == t ? Palette.accent : .clear)
                                .frame(height: 3)
                        }
                }
                if t == .character {
                    Rectangle().fill(Palette.panelBorder).frame(width: 1, height: 20)
                }
            }
        }
        .background(Palette.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.panelBorder).frame(height: 1) }
    }

    // MARK: - 一覧(4列グリッド)

    private var characterGrid: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(game.data.characters) { chara in
                PartyCard(spriteKey: chara.jobID, name: chara.displayName,
                          selected: game.data.partyCharacterIDs.contains(chara.id))
                    .onTapGesture { game.togglePartyCharacter(chara) }
                    .onLongPressGesture { detail = .character(chara.id) }
            }
        }
    }

    @ViewBuilder
    private var otomoGrid: some View {
        if game.data.otomos.isEmpty {
            Text("オトモがいない。卵を孵化させよう")
                .font(.caption)
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 8) {
                if game.data.partyOtomoIDs.count >= AppConstants.maxPartyOtomos {
                    Text("オトモは\(AppConstants.maxPartyOtomos)体まで。舞台のオトモをタップで外せる")
                        .font(.caption2)
                        .foregroundStyle(Palette.textSecondary)
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(game.data.otomos) { otomo in
                        PartyCard(spriteKey: otomo.speciesID, name: otomo.displayName,
                                  rarity: otomo.rarity,
                                  selected: game.data.partyOtomoIDs.contains(otomo.id))
                            .onTapGesture { game.togglePartyOtomo(otomo) }
                            .onLongPressGesture { detail = .otomo(otomo.id) }
                    }
                }
            }
        }
    }
}

private enum PartyTab: CaseIterable {
    case character, otomo
    var title: String { self == .character ? "キャラ" : "オトモ" }
}

/// 舞台に立つメンバー(台座・絵・名前)
private struct StageMember: View {
    let spriteKey: String
    let name: String
    let sub: String
    let spriteHeight: CGFloat

    var body: some View {
        VStack(spacing: 2) {
            ZStack(alignment: .bottom) {
                Pedestal(width: spriteHeight * 0.9)
                CharacterSpriteView(spriteKey: spriteKey,
                                    pixelSize: max(3, (spriteHeight / 16).rounded()),
                                    height: spriteHeight)
                    .padding(.bottom, spriteHeight * 0.06)
            }
            .frame(height: spriteHeight + 8)
            Text(name)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 9))
                .foregroundStyle(Palette.textSecondary)
        }
        .contentShape(Rectangle())
    }
}

/// 空き枠(台座だけ+案内)
private struct EmptyStageSlot: View {
    let label: String
    let spriteHeight: CGFloat

    var body: some View {
        VStack(spacing: 2) {
            ZStack(alignment: .bottom) {
                Pedestal(width: spriteHeight * 0.9).opacity(0.6)
                Image(systemName: "plus")
                    .font(.title2.bold())
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.bottom, spriteHeight * 0.3)
            }
            .frame(height: spriteHeight + 8)
            Text("\(label)を選ぶ")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Palette.textSecondary)
            Text(" ").font(.system(size: 9))
        }
        .contentShape(Rectangle())
    }
}

/// 楕円の台座
private struct Pedestal: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            Ellipse().fill(Color(red: 0.36, green: 0.30, blue: 0.24))
                .offset(y: 4)
            Ellipse().fill(Color(red: 0.55, green: 0.47, blue: 0.36))
        }
        .frame(width: width, height: width * 0.28)
    }
}

/// 編成カード(一覧のカードと同じ見た目+編成中バッジ)
private struct PartyCard: View {
    let spriteKey: String
    let name: String
    var rarity: Rarity? = nil
    let selected: Bool

    var body: some View {
        VStack(spacing: 5) {
            if let rarity { StarsView(rarity: rarity) }
            CharacterSpriteView(spriteKey: spriteKey, pixelSize: 4, height: 56)
                .frame(height: 56)
            Text(name)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .pixelCardStyle(selected: selected)
        .overlay(alignment: .topTrailing) {
            if selected {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .heavy))
                    .padding(4)
                    .background(Circle().fill(Palette.accent))
                    .foregroundStyle(Palette.background)
                    .offset(x: 3, y: -3)
            }
        }
        .contentShape(Rectangle())
    }
}

/// 詳細シートの対象
private enum PartyDetail: Identifiable {
    case character(UUID)
    case otomo(UUID)
    var id: UUID {
        switch self {
        case .character(let id), .otomo(let id): id
        }
    }
}
