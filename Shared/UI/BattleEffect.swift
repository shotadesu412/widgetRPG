import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 戦闘エフェクト(PixelLab VFX で作成。素材は Tools/SpriteGen/fx、取り込みは import_fx.py)。
/// アセット名は fx_<rawValue>_<n>。各コマはアンカー(エフェクトの原点)が画像の中心に来るよう置き直してある
enum BattleEffectKind: String, CaseIterable {
    case fire, water, electric, wind, dark
    case ultimate, heal, status, hit

    /// 属性攻撃のエフェクト
    static func element(_ e: Element) -> BattleEffectKind {
        switch e {
        case .fire: .fire
        case .water: .water
        case .electric: .electric
        case .wind: .wind
        case .dark: .dark
        }
    }

    /// 1コマの秒数(VFX の書き出し JSON の duration)
    var frameDuration: Double {
        switch self {
        case .electric: 0.056
        case .hit, .water, .wind: 0.063
        case .status: 0.083
        default: 0.071
        }
    }

    /// 足元に出すか(水しぶき・必殺の光柱は地面から立ち上がる)
    var anchoredAtFeet: Bool { self == .ultimate || self == .water }

    var frameCount: Int { BattleEffectAssets.frameCount(self) }
    var duration: Double { Double(max(frameCount, 1)) * frameDuration }
}

/// 対象に重ねて再生するエフェクト1回分
struct BattleEffect: Identifiable {
    let id = UUID()
    let kind: BattleEffectKind
    var age: Double = 0
    var isFinished: Bool { age >= kind.duration }
    var frameIndex: Int { min(Int(age / kind.frameDuration), max(kind.frameCount - 1, 0)) }
}

enum BattleEffectAssets {
    private static var cache: [BattleEffectKind: Int] = [:]

    /// 連番が途切れるまで数える(アセットが無ければ 0 = 何も出さない)
    static func frameCount(_ kind: BattleEffectKind) -> Int {
        if let n = cache[kind] { return n }
        var n = 0
        #if canImport(UIKit)
        while n < 32, UIImage(named: "fx_\(kind.rawValue)_\(n)") != nil { n += 1 }
        #else
        n = 1 // ヘッドレス(Playtest)では寿命の計算にだけ使う
        #endif
        cache[kind] = n
        return n
    }

    static func sourceSize(_ kind: BattleEffectKind) -> CGFloat {
        #if canImport(UIKit)
        UIImage(named: "fx_\(kind.rawValue)_0").map { $0.size.width * $0.scale } ?? 0
        #else
        0
        #endif
    }
}

/// エフェクトの1コマを、キャラと同じドットの大きさで表示する(中心=アンカー)
struct BattleEffectView: View {
    let effect: BattleEffect
    /// 1ドットの画面上の大きさ(キャラと揃える)
    let dotPoints: CGFloat

    var body: some View {
        let side = BattleEffectAssets.sourceSize(effect.kind) * dotPoints
        if effect.kind.frameCount > 0 {
            Image("fx_\(effect.kind.rawValue)_\(effect.frameIndex)")
                .interpolation(.none)
                .resizable()
                .frame(width: side, height: side)
                .allowsHitTesting(false)
        }
    }
}
