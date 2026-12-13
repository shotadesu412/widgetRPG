#!/usr/bin/env python3
"""アニメのコマから、確認用のGIFと index.html を作る(複数並べて比較できる)。

    python3 preview.py --out prev  待機=out/archer_idle_*.png  攻撃=attack.gif
    python3 preview.py --out prev  "PL攻撃=pl_*.png"

ラベル=入力(GIF か連番PNG。ワイルドカード可)。暗い背景・4倍・最近傍で拡大する。
"""

from __future__ import annotations

import argparse
import glob
import html
from pathlib import Path

from PIL import Image, ImageSequence

SCALE = 4
BG = (24, 28, 48, 255)


def frames_of(spec: str) -> list[Image.Image]:
    paths = sorted(glob.glob(spec)) or [spec]
    if len(paths) == 1 and paths[0].lower().endswith(".gif"):
        return [f.convert("RGBA") for f in ImageSequence.Iterator(Image.open(paths[0]))]
    return [Image.open(p).convert("RGBA") for p in paths]


def to_gif(frames: list[Image.Image], path: Path, ms: int) -> None:
    out = []
    for f in frames:
        c = Image.new("RGBA", f.size, BG)
        c.alpha_composite(f)
        out.append(c.resize((f.width * SCALE, f.height * SCALE), Image.NEAREST).convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=ms, loop=0)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("items", nargs="+", help="ラベル=入力")
    ap.add_argument("--out", default="preview")
    ap.add_argument("--ms", type=int, default=150, help="1コマの表示時間(ミリ秒)")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    cards = []
    for i, item in enumerate(args.items):
        label, _, spec = item.partition("=")
        frames = frames_of(spec)
        name = f"{i}.gif"
        to_gif(frames, out / name, args.ms)
        cards.append(f'<div style="display:inline-block;margin:8px"><div>{html.escape(label)} ({len(frames)}コマ)</div>'
                     f'<img src="{name}" style="image-rendering:pixelated"></div>')
    (out / "index.html").write_text(
        '<!doctype html><meta charset=utf-8><body style="background:#111;color:#eee;font-family:sans-serif">'
        + "".join(cards))
    print("開く: open", (out / "index.html").resolve())


if __name__ == "__main__":
    main()
