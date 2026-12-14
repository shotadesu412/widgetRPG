import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// キャラ絵のアニメーション状態。1状態につき画像を何枚でも差し込める(連番が途切れたところまで)。
///
/// 画像アセットの命名規則: `<spriteKey>_<state>_<frame>`
///   例) 剣士の待機4枚 → `swordsman_idle_0` 〜 `swordsman_idle_3`
///       通常攻撃8枚   → `swordsman_attackNormal_0` 〜 `_7`
///
/// spriteKey は 職ID(swordsman 等)/ オトモ種族ID / 敵ID。
/// 画像が無い状態は近い状態の絵へ、それも無ければコード描画のプレースホルダへフォールバックする。
enum SpriteState: String, CaseIterable {
    case idle          // 待機(ループ)
    case attackNormal  // 通常攻撃(1回再生)
    case attackSkill   // スキル攻撃(1回再生)
    case hurt          // 被弾(1回再生)
    case down          // 戦闘不能(1回再生して最後のコマで止まる)
    case ultimate      // 必殺(1回再生)

    /// 探しにいく最大枚数(PixelLab の生成上限に合わせる)
    static let maxFrames = 16

    /// 待機のようにループ再生するか
    var loops: Bool { self == .idle }

    /// 1コマの表示時間(秒)。一時状態は holdDuration の間に再生し切れる速さにする
    var frameDuration: Double {
        switch self {
        case .idle: 0.22
        case .attackNormal, .attackSkill: 0.06
        case .ultimate: 0.07
        case .hurt: 0.08
        case .down: 0.1
        }
    }

    /// 一時状態が自動で待機へ戻るまでの保持時間。idle / down は戻らない(nil)
    var holdDuration: Double? {
        switch self {
        case .idle, .down: nil
        case .ultimate: 0.6
        case .attackNormal, .attackSkill: 0.5
        case .hurt: 0.35
        }
    }

    /// この状態の絵が無いときに代わりに使う状態(順に探す)
    var fallbacks: [SpriteState] {
        switch self {
        case .idle: []
        case .attackNormal: [.idle]
        case .attackSkill: [.attackNormal, .idle]
        case .ultimate: [.attackSkill, .attackNormal, .idle]
        case .hurt, .down: [.idle]
        }
    }

    var label: String {
        switch self {
        case .idle: "待機"
        case .attackNormal: "通常攻撃"
        case .attackSkill: "スキル"
        case .hurt: "被弾"
        case .down: "戦闘不能"
        case .ultimate: "必殺"
        }
    }
}

/// 画像アセットの存在確認と解決。存在チェックは結果をキャッシュする。
enum SpriteAssets {
    private static var existenceCache: [String: Bool] = [:]

    static func imageName(_ key: String, _ state: SpriteState, frame: Int) -> String {
        "\(key)_\(state.rawValue)_\(frame)"
    }

    private static func exists(_ name: String) -> Bool {
        if let hit = existenceCache[name] { return hit }
        #if canImport(UIKit)
        let found = UIImage(named: name) != nil
        #else
        let found = false
        #endif
        existenceCache[name] = found
        return found
    }

    /// 待機1コマ目の元の高さ(px)。画像が無ければ nil
    static func sourceHeight(_ key: String) -> CGFloat? {
        #if canImport(UIKit)
        UIImage(named: imageName(key, .idle, frame: 0))?.size.height
        #else
        nil
        #endif
    }

    /// 指定状態で実在するフレーム画像名の配列(0番から連番が途切れるまで)。
    /// 無ければ fallbacks の順に探し、どれも無ければ空(=プレースホルダ)。
    static func frames(for key: String, state: SpriteState) -> [String] {
        for s in [state] + state.fallbacks {
            var names: [String] = []
            for i in 0..<SpriteState.maxFrames {
                let name = imageName(key, s, frame: i)
                guard exists(name) else { break }
                names.append(name)
            }
            if !names.isEmpty { return names }
        }
        return []
    }
}

/// キャラ絵の表示ビュー(アプリ・ウィジェット共用)。
/// 画像アセットがあれば状態に応じた絵を、無ければコード描画のドット絵を表示する。
struct CharacterSpriteView: View {
    @Environment(\.displayScale) private var displayScale
    let spriteKey: String
    var state: SpriteState = .idle
    /// プレースホルダのドット寸法。画像アセット時の高さの基準にもなる
    var pixelSize: CGFloat = 4
    /// 画像アセット表示時の高さ(nilなら pixelSize から概算)
    var height: CGFloat?
    /// 敵など左右反転して表示する
    var flipped = false
    /// ウィジェットなど、コマ送りアニメを止めたい場合は false
    var animated = true

    /// 一時状態(攻撃など)を最初のコマから再生するための開始時刻
    @State private var stateStart = Date()

    private var resolvedHeight: CGFloat { height ?? pixelSize * 12 }

    var body: some View {
        let frames = SpriteAssets.frames(for: spriteKey, state: state)
        content(frames: frames)
            .scaleEffect(x: flipped ? -1 : 1, y: 1)
            .onChange(of: state) { _, _ in stateStart = Date() }
    }

    @ViewBuilder
    private func content(frames: [String]) -> some View {
        if frames.isEmpty {
            PlaceholderSpriteView(spriteKey: spriteKey, state: state, pixelSize: pixelSize)
        } else if animated, frames.count > 1 {
            TimelineView(.periodic(from: .now, by: state.frameDuration)) { ctx in
                imageView(frames[frameIndex(at: ctx.date, count: frames.count)])
            }
        } else if !animated, state == .down, let last = frames.last {
            imageView(last) // 静止表示でも戦闘不能は倒れた姿にする
        } else {
            imageView(frames[0])
        }
    }

    private func imageView(_ name: String) -> some View {
        // 1ドット=整数個の画面ピクセルになる高さへ丸める(ドットのガタつき防止)
        #if canImport(UIKit)
        let source = UIImage(named: name)?.size.height ?? resolvedHeight
        #else
        // ヘッドレス(Tools/Playtest)では画像を読めないので目安の高さをそのまま使う
        let source = resolvedHeight
        #endif
        let snapped = PixelSnap.size(source: source, target: resolvedHeight,
                                     displayScale: displayScale)
        return Image(name)
            .interpolation(.none) // ドット絵をぼかさない
            .resizable()
            .scaledToFit()
            .frame(height: snapped)
    }

    private func frameIndex(at date: Date, count: Int) -> Int {
        guard count > 1 else { return 0 }
        if state.loops {
            let step = Int(date.timeIntervalSinceReferenceDate / state.frameDuration)
            return ((step % count) + count) % count
        }
        // 1回再生: 状態に入った時刻から進め、最後のコマで止める
        let step = Int(max(0, date.timeIntervalSince(stateStart)) / state.frameDuration)
        return min(step, count - 1)
    }
}

/// 画像アセットが無いときのコード描画。状態ごとに簡易な演出(移動・傾き・色・発光)を付ける。
struct PlaceholderSpriteView: View {
    let spriteKey: String
    var state: SpriteState = .idle
    var pixelSize: CGFloat = 4

    var body: some View {
        PixelSpriteView(spriteKey: spriteKey, pixelSize: pixelSize)
            .rotationEffect(.degrees(state == .down ? 90 : 0))
            .offset(x: offsetX, y: state == .down ? pixelSize * 2 : 0)
            .scaleEffect(state == .ultimate ? 1.15 : 1.0)
            .opacity(state == .down ? 0.4 : 1.0)
            // 重ね塗りだと透明部分まで四角く染まるので、乗算で絵の部分だけ染める
            .colorMultiply(state == .hurt ? Color(red: 1.0, green: 0.55, blue: 0.55)
                           : state == .ultimate ? Color(red: 0.7, green: 1.0, blue: 1.0) : .white)
    }

    private var offsetX: CGFloat {
        switch state {
        case .attackNormal: pixelSize * 2
        case .attackSkill: pixelSize * 3
        case .hurt: -pixelSize * 1.5
        default: 0
        }
    }
}
