#!/usr/bin/env python3
"""アニメ(GIF または連番PNG)のコマを、状態ごとのアセットとして取り込む。

    python3 import_anim.py anim.gif --key archer --state idle --dry-run
    python3 import_anim.py frames/pl_attack_*.png --key archer --state attackNormal --pick 1

- 既定は全コマを取り込む(アプリ側は連番が途切れるまで再生する。最大16)。--pick で間引ける
- --frames 0,3 で手動指定も可
- 既定は全コマで同じ位置合わせをする(足元と中央は共通のずれ。動きは残る)
- --keep-position: 取り込み済みの待機絵から PixelLab で動かしたコマ用。位置を一切動かさない
  (待機と各状態で立ち位置がずれないようにする)
- 名前: <key>_<state>_<n>。xcodegen generate を忘れずに
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageSequence

import import_sprite as imp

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
    ap.add_argument("--keep-position", action="store_true", help="位置合わせをせず、背景とゴミの除去だけ行う")
    ap.add_argument("--assets", default=str(imp.DEFAULT_ASSETS))
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    frames = load_frames(args.inputs)
    size = frames[0].size[0]
    if any(f.size != (size, size) for f in frames) or size not in imp.ALLOWED_CANVAS:
        sys.exit("64x64 か 96x96 で、全コマ同じ寸法のみ対応です")
    if args.frames:
        idx = [int(i) for i in args.frames.split(",")]
    else:
        idx = imp.pick_frames(len(frames), args.pick or len(frames))
    if any(i < 0 or i >= len(frames) for i in idx):
        sys.exit(f"コマ番号が範囲外です(0〜{len(frames) - 1})")
    chosen = [frames[i] for i in idx]
    if args.keep_position:
        out = [imp.remove_specks(imp.remove_background(f)) for f in chosen]
    else:
        out = imp.process_sequence(chosen, size)
    print(f"{args.key}/{args.state}: 元 {len(frames)} コマから {idx} を取り込み")
    if not args.dry_run:  # 前回のほうがコマが多いと古いコマが残って再生されるので消す
        import shutil
        n = len(out)
        while (old := Path(args.assets) / f"{args.key}_{args.state}_{n}.imageset").exists():
            shutil.rmtree(old)
            n += 1
    for n, im in enumerate(out):
        name = f"{args.key}_{args.state}_{n}"
        m = imp.metrics(im)
        print(f"  {name}: 外形 {m['bbox_w']}x{m['bbox_h']}")
        if not args.dry_run:
            imp.write_imageset(im, Path(args.assets), name)


if __name__ == "__main__":
    main()
