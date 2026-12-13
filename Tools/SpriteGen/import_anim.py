#!/usr/bin/env python3
"""アニメ(GIF または連番PNG)のコマを、状態ごとのアセットとして取り込む。

    python3 import_anim.py anim.gif --key archer --state idle --dry-run
    python3 import_anim.py frames/pl_attack_*.png --key archer --state attackNormal --pick 1

- 状態ごとの枚数は SpriteState.frameCount に合わせる(idle/ultimate=2、他=1)。--pick で変更可
- 元コマが多いときは等間隔で選ぶ(--frames 0,3 で手動指定も可)
- 全コマで同じ位置合わせをする(足元と中央は共通のずれ。動きは残る)
- 名前: <key>_<state>_<n>。xcodegen generate を忘れずに
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageSequence

import import_sprite as imp

FRAME_COUNT = {"idle": 2, "ultimate": 2}  # それ以外は1(SpriteState.frameCount)
STATES = ["idle", "attackNormal", "attackSkill", "hurt", "down", "ultimate"]


def load_frames(inputs: list[str]) -> list[Image.Image]:
    if len(inputs) == 1 and inputs[0].lower().endswith(".gif"):
        return [f.convert("RGBA") for f in ImageSequence.Iterator(Image.open(inputs[0]))]
    return [Image.open(p).convert("RGBA") for p in sorted(inputs)]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("inputs", nargs="+")
    ap.add_argument("--key", required=True)
    ap.add_argument("--state", required=True, choices=STATES)
    ap.add_argument("--pick", type=int, help="取り込む枚数(既定は状態ごとの枚数)")
    ap.add_argument("--frames", help="使うコマ番号をカンマ区切りで指定")
    ap.add_argument("--assets", default=str(imp.DEFAULT_ASSETS))
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    frames = load_frames(args.inputs)
    if any(f.size != (imp.CANVAS, imp.CANVAS) for f in frames):
        sys.exit(f"{imp.CANVAS}x{imp.CANVAS} のコマのみ対応です")
    if args.frames:
        idx = [int(i) for i in args.frames.split(",")]
    else:
        idx = imp.pick_frames(len(frames), args.pick or FRAME_COUNT.get(args.state, 1))
    if any(i < 0 or i >= len(frames) for i in idx):
        sys.exit(f"コマ番号が範囲外です(0〜{len(frames) - 1})")
    out = imp.process_sequence([frames[i] for i in idx])
    print(f"{args.key}/{args.state}: 元 {len(frames)} コマから {idx} を取り込み")
    for n, im in enumerate(out):
        name = f"{args.key}_{args.state}_{n}"
        m = imp.metrics(im)
        print(f"  {name}: 外形 {m['bbox_w']}x{m['bbox_h']}")
        if not args.dry_run:
            imp.write_imageset(im, Path(args.assets), name)


if __name__ == "__main__":
    main()
