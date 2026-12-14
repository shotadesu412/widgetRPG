#!/usr/bin/env python3
"""Stable Audio 2.5 で効果音を作り、アプリに取り込む。

    python3 Tools/SoundGen/gen.py              # 未生成のものだけ作る
    python3 Tools/SoundGen/gen.py hit_fire     # 指定したものを作り直す
    python3 Tools/SoundGen/gen.py --dry-run    # 何を作るか・費用の目安だけ表示

- APIキーは ~/.config/stability/key(chmod 600)。リポジトリには入れない
- 1回 8クレジット($0.08)。失敗した生成は課金されない
- 生成した wav は Tools/SoundGen/raw/ に残す(作り直しの比較用)
- 頭の無音を削り、長さを切り詰め、末尾をフェードして WidgetRPG/Sounds/<name>.caf に書き出す
  (afconvert / macOS 標準)。アプリ側は SoundPlayer が名前で再生する
- ゲームの雰囲気: ダークファンタジー。派手すぎず、短く、乾いた音
"""

from __future__ import annotations

import argparse
import io
import subprocess
import sys
import urllib.request
import uuid
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
RAW = HERE / "raw"
OUT = ROOT / "WidgetRPG" / "Sounds"
KEY = Path.home() / ".config" / "stability" / "key"
URL = "https://api.stability.ai/v2beta/audio/stable-audio-2/text-to-audio"
CREDITS_PER_SOUND = 8

STYLE = "dark fantasy RPG game sound effect, single short one-shot, dry, no music, no voice"

# 名前: (説明文, 生成する秒数, 使う最大秒数)
SOUNDS: dict[str, tuple[str, float, float]] = {
    "hit_slash": ("a quick sword slash cutting flesh, steel swish and thud", 2, 0.6),
    "hit_fire": ("a burst of fire igniting with a whoosh and crackle", 2, 0.9),
    "hit_water": ("a heavy water splash impact", 2, 0.8),
    "hit_electric": ("a sharp electric zap and crackling spark", 2, 0.7),
    "hit_wind": ("a fast wind gust slicing through air, whoosh", 2, 0.7),
    "hit_dark": ("a deep ominous dark magic impact with a low rumble", 2, 1.0),
    "ultimate": ("a powerful holy beam slamming down from the sky, deep boom and shimmering ring", 3, 1.6),
    "heal": ("a soft magical healing chime with gentle sparkles", 2, 1.0),
    "status": ("a sinister cursed hiss with a faint ghostly whisper of smoke", 2, 1.0),
    "down": ("a body collapsing heavily onto stone ground", 2, 0.9),
    "victory": ("a short triumphant brass fanfare stinger, dark medieval", 4, 2.5),
    "defeat": ("a short somber low bell toll, defeat", 4, 2.5),
    "ui_tap": ("a tiny soft wooden click, menu button", 1, 0.15),
    "ui_confirm": ("a short metallic confirm chime, menu select", 1, 0.4),
    "coin": ("a few gold coins clinking", 1, 0.6),
    "hatch": ("an egg shell cracking open with a small magical sparkle", 2, 1.2),
}


def read_key() -> str:
    if not KEY.exists():
        sys.exit(f"APIキーがありません: {KEY} に置いてください(chmod 600)")
    return KEY.read_text().strip()


def request(prompt: str, seconds: float, key: str) -> bytes:
    boundary = uuid.uuid4().hex
    fields = {
        "prompt": f"{STYLE}, {prompt}",
        "model": "stable-audio-2.5",
        "duration": str(seconds),
        "output_format": "wav",
    }
    body = io.BytesIO()
    for k, v in fields.items():
        body.write(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode())
    body.write(f"--{boundary}--\r\n".encode())
    req = urllib.request.Request(URL, data=body.getvalue(), method="POST", headers={
        "authorization": f"Bearer {key}",
        "accept": "audio/*",
        "content-type": f"multipart/form-data; boundary={boundary}",
        "stability-client-id": "widgetrpg-soundgen",
    })
    with urllib.request.urlopen(req, timeout=120) as res:
        return res.read()


def trim(src: Path, dst: Path, max_seconds: float) -> None:
    """頭の無音を削り、最大秒数で切って末尾 40ms をフェードアウト"""
    with wave.open(str(src)) as w:
        params = w.getparams()
        frames = w.readframes(w.getnframes())
    width, ch, rate = params.sampwidth, params.nchannels, params.framerate
    assert width == 2, "16bit wav を想定"
    import array
    samples = array.array("h", frames)
    threshold = 600
    start = next((i for i, s in enumerate(samples) if abs(s) > threshold), 0)
    start -= start % ch
    end = min(len(samples), start + int(max_seconds * rate) * ch)
    cut = samples[start:end]
    fade = min(len(cut) // ch, int(0.04 * rate))
    for i in range(fade):
        g = 1 - (i + 1) / fade
        for c in range(ch):
            idx = len(cut) - (fade - i) * ch + c
            cut[idx] = int(cut[idx] * g)
    tmp = dst.with_suffix(".trim.wav")
    with wave.open(str(tmp), "wb") as w:
        w.setparams(params)
        w.writeframes(cut.tobytes())
    subprocess.run(["afconvert", "-f", "caff", "-d", "aac", str(tmp), str(dst)], check=True)
    tmp.unlink()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    names = args.names or [n for n in SOUNDS if not (OUT / f"{n}.caf").exists()]
    unknown = [n for n in names if n not in SOUNDS]
    if unknown:
        sys.exit(f"不明な名前: {unknown}")
    print(f"{len(names)}個 / 約{len(names) * CREDITS_PER_SOUND}クレジット(${len(names) * CREDITS_PER_SOUND / 100:.2f})")
    if args.dry_run or not names:
        return
    key = read_key()
    RAW.mkdir(exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for n in names:
        prompt, secs, keep = SOUNDS[n]
        raw = RAW / f"{n}.wav"
        raw.write_bytes(request(prompt, secs, key))
        trim(raw, OUT / f"{n}.caf", keep)
        print("ok", n)


if __name__ == "__main__":
    main()
