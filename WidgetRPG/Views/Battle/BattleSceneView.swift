import SwiftUI

/// ATB戦闘の共通シーン(通常ボス戦と開発用の調整ステージで共用)。
/// 左に味方、右に敵を表示。ゲージはメモリ無しの緑→赤グラデーション。
struct BattleSceneView: View {
    @ObservedObject var engine: BattleEngine
    let title: String
    /// 戦闘を離脱(逃げる・閉じる)
    var onExit: () -> Void
    /// 決着後の続行ボタン。結果を渡す
    var onFinish: (BattleEngine.BattleResult) -> Void
    /// 決着後ボタンのラベル(勝敗別)
    var finishLabel: (BattleEngine.BattleResult) -> String = { $0 == .victory ? "戦利品を持ち帰る" : "拠点に戻る" }
    /// 調整用の「もう一度」など追加操作
    var extraResultButton: (label: String, action: () -> Void)?

    @State private var running = true
    /// 簡易詳細を表示中のユニットID(表示中は戦闘を一時停止)
    @State private var quickDetailID: UUID?
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .top) {
            BattleFieldBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                field
                battleLog
                resultFooter
            }
        }
        .onAppear {
            // 開発用: DEV_QUICK=1 で開戦2.5秒後に簡易詳細を自動表示(スクショ確認用)
            if ProcessInfo.processInfo.environment["DEV_QUICK"] == "1" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    quickDetailID = engine.allies.first?.id
                }
            }
        }
        .onReceive(timer) { _ in
            guard running, engine.result == nil, quickDetailID == nil else { return }
            let before = Set((engine.allies + engine.enemies).flatMap { $0.effects.map(\.id) })
            let aliveBefore = Set((engine.allies + engine.enemies).filter(\.isAlive).map(\.id))
            engine.tick(deltaTime: 0.05)
            playSounds(effectsBefore: before, aliveBefore: aliveBefore)
        }
        .sheet(isPresented: Binding(
            get: { quickDetailID != nil },
            set: { if !$0 { quickDetailID = nil } }
        )) {
            if let id = quickDetailID {
                BattleQuickDetailView(engine: engine, selectedID: id)
            }
        }
    }

    /// 1ティックで新しく出たエフェクト・倒れたユニット・決着に合わせて効果音を鳴らす
    private func playSounds(effectsBefore: Set<UUID>, aliveBefore: Set<UUID>) {
        let sounds = SoundPlayer.shared
        var played = Set<BattleEffectKind>()
        for unit in (engine.allies + engine.enemies) {
            for effect in unit.effects where !effectsBefore.contains(effect.id) && !played.contains(effect.kind) {
                played.insert(effect.kind)
                sounds.play(SoundPlayer.Sound(effect: effect.kind))
            }
            if aliveBefore.contains(unit.id), !unit.isAlive { sounds.play(.down, volume: 0.8) }
        }
        if let result = engine.result {
            sounds.play(result == .victory ? .victory : .defeat)
        }
    }

    /// 味方を左、敵を右に、フィールドへ直接並べる(カードは使わない)。
    /// 縦に等間隔で置き、横は1体ごとに少しずらして奥行きを出す。
    private var field: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(engine.allies.enumerated()), id: \.element.id) { i, unit in
                    FieldUnitView(unit: unit, spriteHeight: Self.fieldHeight(for: unit.spriteKey))
                        .position(Self.slot(i, of: engine.allies.count, ally: true, in: geo.size))
                        .onTapGesture { quickDetailID = unit.id }
                }
                ForEach(Array(engine.enemies.enumerated()), id: \.element.id) { i, unit in
                    FieldUnitView(unit: unit, spriteHeight: Self.fieldHeight(for: unit.spriteKey))
                        .position(Self.slot(i, of: engine.enemies.count, ally: false, in: geo.size))
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    /// フィールドでは全員の1ドットを同じ大きさ(約1.67pt)にそろえる。
    /// 64×64 の絵は約107pt、96×96 のボスは約160pt になる。絵が無ければ 64 扱い。
    static let fieldDotPoints: CGFloat = 5.0 / 3.0
    static func fieldHeight(for spriteKey: String) -> CGFloat {
        (SpriteAssets.sourceHeight(spriteKey) ?? 64) * fieldDotPoints
    }

    /// i 番目(全 n 体)の立ち位置。1体だけなら中央、複数なら上下に等分。
    static func slot(_ i: Int, of n: Int, ally: Bool, in size: CGSize) -> CGPoint {
        let top = size.height * 0.16, bottom = size.height * 0.86
        let y = n <= 1 ? (top + bottom) / 2 : top + (bottom - top) * CGFloat(i) / CGFloat(n - 1)
        let stagger: CGFloat = (i % 2 == 0 ? -1 : 1) * size.width * 0.05
        let x = (ally ? size.width * 0.27 : size.width * 0.73) + (n <= 1 ? 0 : (ally ? stagger : -stagger))
        return CGPoint(x: x, y: y)
    }

    private var header: some View {
        HStack {
            Text(title)
                .sectionHeading()
            Spacer()
            if engine.result == nil {
                Button("逃げる") { onExit() }
                    .font(.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Palette.background.opacity(0.75))
    }

    private var battleLog: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(engine.log.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .font(.caption)
                            .foregroundStyle(line.contains("毒") ? Palette.poison : Palette.textSecondary)
                            .id(index)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
            }
            .frame(height: 64)
            .background(Palette.background.opacity(0.75))
            .onChange(of: engine.log.count) { _, count in
                withAnimation { proxy.scrollTo(count - 1, anchor: .bottom) }
            }
        }
    }

    @ViewBuilder
    private var resultFooter: some View {
        if let result = engine.result {
            VStack(spacing: 10) {
                Text(result == .victory ? "勝利!!" : "敗北……")
                    .font(.title2.bold())
                    .foregroundStyle(result == .victory ? Palette.accent : Palette.danger)
                HStack(spacing: 10) {
                    if let extra = extraResultButton {
                        Button(extra.label, action: extra.action)
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 10).stroke(Palette.panelBorder))
                            .foregroundStyle(Palette.textPrimary)
                    }
                    Button {
                        onFinish(result)
                    } label: {
                        Text(finishLabel(result))
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Palette.panel))
                            .foregroundStyle(Palette.textPrimary)
                    }
                }
            }
            .padding()
        } else {
            Color.clear.frame(height: 12)
        }
    }
}

/// フィールドに立つユニット。足元に影、その下に名前・HP・ATB・スロット・スキル名。
/// 被弾/回復の数値は頭上に浮かべる。
struct FieldUnitView: View {
    let unit: BattleEngine.Unit
    /// 画像アセット時の表示高さ(1ドット=整数pxに丸められる)
    let spriteHeight: CGFloat

    var body: some View {
        VStack(spacing: 3) {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(.black.opacity(0.35))
                    .frame(width: spriteHeight * 0.7, height: spriteHeight * 0.14)
                    .offset(y: spriteHeight * 0.04)
                sprite
            }
            .frame(height: spriteHeight)
            .overlay { effects }
            .overlay(alignment: .top) { floatingNumber }

            status
                .frame(width: 118)
        }
        .opacity(unit.isAlive ? 1.0 : 0.35)
        .contentShape(Rectangle())
    }

    /// 属性ヒット・必殺・回復・状態異常のエフェクト。キャラと同じドットの大きさで、
    /// 体の中心(水しぶき・光柱は足元)にエフェクトの原点を合わせる
    private var effects: some View {
        let dot = spriteHeight / (SpriteAssets.sourceHeight(unit.spriteKey) ?? 64)
        return ZStack {
            ForEach(unit.effects) { effect in
                BattleEffectView(effect: effect, dotPoints: dot)
                    .offset(y: effect.kind.anchoredAtFeet ? spriteHeight / 2 : 0)
            }
        }
        .frame(width: spriteHeight, height: spriteHeight)
        .allowsHitTesting(false)
    }

    private var sprite: some View {
        CharacterSpriteView(spriteKey: unit.spriteKey, state: unit.visualState,
                            pixelSize: max(3, (spriteHeight / 16).rounded()),
                            height: spriteHeight, flipped: !unit.isAlly)
            .animation(.easeInOut(duration: 0.12), value: unit.visualState)
            // 毒のときは紫に染める(重ね塗りだと透明部分まで四角く染まるので乗算にする)
            .colorMultiply(unit.poisoned ? Color(red: 0.85, green: 0.6, blue: 1.0) : .white)
    }

    private var status: some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Text(unit.name)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(unit.hasAilment ? Palette.poison : Palette.textPrimary)
                    .lineLimit(1)
                ForEach(unit.ailmentList, id: \.self) { ailment in
                    Text(ailment.label)
                        .font(.system(size: 7).bold())
                        .padding(.horizontal, 2).padding(.vertical, 1)
                        .background(Capsule().fill(badgeColor(ailment)))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            bar(value: Double(unit.hp) / Double(max(unit.maxHP, 1)),
                color: unit.poisoned ? Palette.poison : Palette.hpGreen, height: 6)
            bar(value: min(unit.gauge, 1.0), color: Palette.atbColor(progress: unit.gauge), height: 3)
            if unit.isAlly { slotRow }
        }
        .padding(.horizontal, UITheme.skin == .gothic ? 9 : 6)
        .padding(.vertical, UITheme.skin == .gothic ? 7 : 4)
        .background {
            if UITheme.skin == .gothic {
                UIPack.panelThin.opacity(0.92)
            } else {
                RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.45))
            }
        }
        // 行動ごとにスキル名を足元へ(高さは確保しておき、出入りで揺れないようにする)
        .overlay(alignment: .bottom) {
            Text(unit.actionLabel ?? " ")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(Palette.accent)
                .shadow(color: .black, radius: 1, x: 0, y: 1)
                .lineLimit(1)
                .fixedSize()
                .offset(y: 16)
                .opacity(unit.actionLabel == nil ? 0 : 1)
        }
    }

    private func badgeColor(_ ailment: Ailment) -> Color {
        switch ailment {
        case .poison: Palette.poison
        case .burn: Palette.danger
        case .brainwash: Color(red: 0.85, green: 0.45, blue: 0.65)
        case .reverse: Color(red: 0.40, green: 0.55, blue: 0.85)
        case .weakness, .attackDown, .speedDown: Color(white: 0.45)
        }
    }

    private func bar(value: Double, color: Color, height: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.6))
                Capsule().fill(color).frame(width: geo.size.width * CGFloat(max(0, value)))
            }
        }
        .frame(height: height)
    }

    private var slotRow: some View {
        HStack(spacing: 3) {
            ForEach(unit.slots.indices, id: \.self) { index in
                Circle()
                    .fill(index == unit.slotIndex ? Palette.accent : Palette.panelBorder)
                    .frame(width: 5, height: 5)
            }
            if unit.ultimate != nil {
                Text("必殺 \(unit.loops)/\(unit.ultimateLoops)")
                    .font(.system(size: 8))
                    .foregroundStyle(unit.ultimateReady ? Palette.danger : Palette.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var floatingNumber: some View {
        if let f = unit.floating {
            let progress = f.age / f.life
            Text(f.kind == .heal ? "+\(f.value)" : "\(f.value)")
                .font(.heading(22))
                .foregroundStyle(f.kind == .heal ? Palette.hpGreen : f.kind == .poison ? Palette.poison : .white)
                // 明るい背景(雲・空)でも読めるよう、四方に黒い縁を付ける
                .shadow(color: .black, radius: 0, x: 1.5, y: 0)
                .shadow(color: .black, radius: 0, x: -1.5, y: 0)
                .shadow(color: .black, radius: 0, x: 0, y: 1.5)
                .shadow(color: .black, radius: 0, x: 0, y: -1.5)
                .offset(y: -10 - CGFloat(progress) * 26)
                .opacity(1.0 - progress)
        }
    }
}

/// 戦闘フィールドの背景(黄昏の荒野。ドット絵を下揃えで敷き、上の余りは空の色で埋める)
struct BattleFieldBackground: View {
    @Environment(\.displayScale) private var displayScale
    /// 背景画像(PixelLab 製、Tools/SpriteGen/bg。没案は bg/alt)
    private let imageName = "battle_bg_moor"
    private let sourceWidth: CGFloat = 240
    private let sourceHeight: CGFloat = 400
    /// 画像の最上段(空)の色。画面が画像より縦長なぶんはこの色で埋める
    private let skyColor = Color(red: 87 / 255, green: 77 / 255, blue: 122 / 255)

    var body: some View {
        GeometryReader { geo in
            // 横幅に合わせつつ 1ドット=整数px に丸める(キャラのドットとほぼ同じ大きさになる)
            let width = PixelSnap.size(source: sourceWidth, target: geo.size.width, displayScale: displayScale)
            let height = width * sourceHeight / sourceWidth
            ZStack(alignment: .bottom) {
                skyColor
                Image(imageName)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: width, height: height)
                // 手前を少し沈めて、ユニットと数値を背景から浮かせる
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}
