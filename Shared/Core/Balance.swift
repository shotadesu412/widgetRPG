import Foundation

/// 進行ペースの調整つまみ(1か所に集約)。
///
/// 目標(2026-12-14 合意): 「探索が終わるたびに開く」プレイで **1日合計1時間・約1か月で全クリア**。
/// 計測は `ENGAGED=1 Tools/Playtest/run.sh`。値を変えたら計測結果をコミットに書く
enum Balance {
    /// 経験値の倍率(探索中に毎分たまる量に掛かる)
    static let expRate = 0.15
    /// メインダンジョンの探索の長さの倍率(ボス確定発見までの分数に掛け、毎分の発見率を割る)
    static let explorationScale = 3.0
    /// 10分ごとのドロップで卵が出る率(%)。残りの比率は素材40 / 装備10 / コイン
    static let eggDropPercent = 3.0
    /// 孵化時間(時間): 普通 / 珍しい / 伝説
    static let hatchHours: (normal: Double, uncommon: Double, legendary: Double) = (1.5, 4, 8)
}
