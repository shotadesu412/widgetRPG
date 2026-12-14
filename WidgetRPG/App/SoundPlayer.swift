import AVFoundation
import Foundation

/// 効果音の再生(アプリのみ。ウィジェットでは鳴らさない)。
/// - 音源は WidgetRPG/Sounds/<名前>.caf(Tools/SoundGen/gen.py で生成)。無ければ何もしない
/// - 初期設定はオン。設定画面の「効果音」で消せる(UserDefaults "sound_enabled")
/// - セッションは ambient: マナーモードでは鳴らさず、他のアプリの音楽を止めない
@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()

    enum Sound: String, CaseIterable {
        case hitSlash = "hit_slash", hitFire = "hit_fire", hitWater = "hit_water"
        case hitElectric = "hit_electric", hitWind = "hit_wind", hitDark = "hit_dark"
        case ultimate, heal, status, down, victory, defeat
        case uiTap = "ui_tap", uiConfirm = "ui_confirm", coin, hatch
    }

    static let enabledKey = "sound_enabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    private var players: [Sound: [AVAudioPlayer]] = [:]
    private var lastPlayed: [Sound: Date] = [:]
    private var sessionReady = false

    private init() {}

    /// 同じ音が短時間に重なりすぎないよう、50ms 以内の連打は間引く(全体攻撃の多段ヒットなど)
    func play(_ sound: Sound, volume: Float = 1.0) {
        guard Self.isEnabled else { return }
        let now = Date()
        if let last = lastPlayed[sound], now.timeIntervalSince(last) < 0.05 { return }
        lastPlayed[sound] = now
        prepareSession()
        guard let player = availablePlayer(for: sound) else { return }
        player.volume = volume
        player.currentTime = 0
        player.play()
    }

    private func prepareSession() {
        guard !sessionReady else { return }
        sessionReady = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    /// 鳴っている途中でも重ねられるよう、音ごとに最大3つまでプレイヤーを持つ
    private func availablePlayer(for sound: Sound) -> AVAudioPlayer? {
        var pool = players[sound] ?? []
        if let idle = pool.first(where: { !$0.isPlaying }) { return idle }
        guard pool.count < 3,
              let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "caf"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return pool.first }
        player.prepareToPlay()
        pool.append(player)
        players[sound] = pool
        return player
    }
}

extension SoundPlayer.Sound {
    /// 戦闘エフェクトに対応する効果音
    init(effect: BattleEffectKind) {
        switch effect {
        case .hit: self = .hitSlash
        case .fire: self = .hitFire
        case .water: self = .hitWater
        case .electric: self = .hitElectric
        case .wind: self = .hitWind
        case .dark: self = .hitDark
        case .ultimate: self = .ultimate
        case .heal: self = .heal
        case .status: self = .status
        }
    }
}
