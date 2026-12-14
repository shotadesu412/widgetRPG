#!/usr/bin/env python3
"""PixelLab VFX の書き出し(fx-<name>.png + .json)を戦闘エフェクトのアセットにする。

    python3 import_fx.py            # fx/ の全エフェクトを取り込む
    python3 import_fx.py fire heal  # 指定したものだけ

- 各コマを「アンカー(エフェクトの原点)が画像の中心に来る」正方形キャンバスに置き直す。
  アプリ側は画像の中心を当てたい位置(体の中心 or 足元)に合わせるだけでよい
- 末尾の空コマは削る(待ち時間になるため)
- 名前: fx_<name>_<n>。1px = 1ドット(キャラと同じ倍率で表示する)
- コマ時間は JSON の duration を使う。アプリ側の表(BattleEffect)にも同じ値を書いている
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

import import_sprite as imp

HERE = Path(__file__).resolve().parent
FX_DIR = HERE / "fx"


def load(name: str) -> tuple[list[Image.Image], tuple[int, int], int]:
    meta = json.loads((FX_DIR / f"fx-{name}.json").read_text())
    sheet = Image.open(FX_DIR / f"fx-{name}.png").convert("RGBA")
    frames = []
    for f in meta["frames"]:
        r = f["frame"]
        frames.append(sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"])))
    a = meta["meta"]["anchor"]
    return frames, (a["x"], a["y"]), meta["frames"][0]["duration"]


def recenter(frames: list[Image.Image], anchor: tuple[int, int]) -> list[Image.Image]:
    w, h = frames[0].size
    ax, ay = anchor
    half = max(ax, w - ax, ay, h - ay)
    size = half * 2
    out = []
    for fr in frames:
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        canvas.alpha_composite(fr, (half - ax, half - ay))
        out.append(canvas)
    return out


def trim_tail(frames: list[Image.Image]) -> list[Image.Image]:
    while len(frames) > 1 and frames[-1].getbbox() is None:
        frames = frames[:-1]
    return frames


def main() -> None:
    names = sys.argv[1:] or sorted(p.stem[3:] for p in FX_DIR.glob("fx-*.json"))
    assets = imp.DEFAULT_ASSETS
    for name in names:
        frames, anchor, ms = load(name)
        frames = trim_tail(recenter(frames, anchor))
        # 古い連番を消す(コマ数が減った場合)
        for old in assets.glob(f"fx_{name}_*.imageset"):
            idx = old.stem.rsplit("_", 1)[-1]
            if idx.isdigit() and int(idx) >= len(frames):
                for f in old.iterdir():
                    f.unlink()
                old.rmdir()
        for i, fr in enumerate(frames):
            imp.write_imageset(fr, assets, f"fx_{name}_{i}")
        print(f"fx_{name}: {len(frames)}コマ {frames[0].size[0]}px {ms}ms")


if __name__ == "__main__":
    main()
